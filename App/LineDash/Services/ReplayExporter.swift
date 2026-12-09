import AVFoundation
import SwiftUI
import UIKit
import LineDashCore

/// Turns a recorded clear into a short MP4: the engine is deterministic, so the recorded finger positions replay the
/// exact same run. Each video frame is drawn with the game's own renderer (no screen recording, no UI on top).
@MainActor
enum ReplayExporter {
    static let fps = 30
    static let size = CGSize(width: 360, height: 640)   // points; rendered at 2x = 720x1280

    /// Returns the file URL of the video. `progress` gets 0...1.
    static func export(stage: Int, label: String, pens: [Pt?], skinHex: UInt32?, rainbow: Bool = false, progress: @escaping (Double) -> Void) async throws -> URL {
        // a folder of its own: an export left behind by a cancel can never touch this one's files
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("replay-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        for old in (try? fm.contentsOfDirectory(at: fm.temporaryDirectory, includingPropertiesForKeys: nil)) ?? []
        where old.lastPathComponent.hasPrefix("replay-") && old != dir && Date().timeIntervalSince((try? old.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) > 600 {
            try? fm.removeItem(at: old)
        }
        let outURL = dir.appendingPathComponent("nazotterun-replay-\(stage + 1).mp4")
        let url = dir.appendingPathComponent("video.mp4")
        let audioURL = dir.appendingPathComponent("audio.m4a")
        let px = CGSize(width: size.width * 2, height: size.height * 2)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: px.width, AVVideoHeightKey: px.height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 4_000_000],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: px.width, kCVPixelBufferHeightKey as String: px.height,
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let s = GameSession()
        let log = ReplaySoundLog()
        s.soundLog = log
        s.skinHex = skinHex
        s.rainbow = rainbow
        s.resize(size)
        s.startReplay(stage: stage, pens: pens)
        let total = pens.count / 2 + fps * 2          // two engine steps per video frame, plus the confetti
        var t0 = 1_000.0
        s.tick(t0)
        var overFrames = 0
        var lastFrame = 0
        for k in 0..<total {
            t0 += 1.0 / Double(fps)
            log.time = Double(k) / Double(fps)
            s.tick(t0)
            if s.phase == .over { overFrames += 1; if overFrames > fps { break } }
            try Task.checkCancellation()   // the player left the result card
            guard writer.status == .writing else { throw writer.error ?? CancellationError() }   // e.g. the app went to the background
            let img: CGImage? = autoreleasepool { frameImage(s, t: t0, label: label) }
            guard let img else { continue }
            var waited = 0
            while !input.isReadyForMoreMediaData {
                waited += 1
                if waited > 2500 || writer.status != .writing { writer.cancelWriting(); throw writer.error ?? CancellationError() }
                try await Task.sleep(nanoseconds: 2_000_000)
            }
            let appended: Bool = autoreleasepool {
                guard let pb = pixelBuffer(img, pool: adaptor.pixelBufferPool, size: px) else { return false }
                return adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(k), timescale: CMTimeScale(fps)))
            }
            if !appended { writer.cancelWriting(); throw writer.error ?? CancellationError() }
            lastFrame = k
            if k % 3 == 0 { progress(Double(k) / Double(total)); await Task.yield() }
        }
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(lastFrame + 1), timescale: CMTimeScale(fps)))
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? CancellationError() }
        try Task.checkCancellation()
        // the sounds of the run, mixed like the game, then put next to the picture (a silent video if this fails)
        let duration = Double(lastFrame + 1) / Double(fps)
        let score = log.score
        let mixed = await Task.detached(priority: .userInitiated) {
            AudioEngine.renderReplayAudio(score, duration: duration, to: audioURL)
        }.value
        try Task.checkCancellation()
        progress(0.97)
        if mixed, await mux(video: url, audio: audioURL, to: outURL) {
            try Task.checkCancellation()
            try? fm.removeItem(at: url); try? fm.removeItem(at: audioURL)
            progress(1)
            return outURL
        }
        try Task.checkCancellation()
        try? fm.removeItem(at: audioURL)
        try fm.moveItem(at: url, to: outURL)
        progress(1)
        return outURL
    }

    /// Puts the AAC track next to the H.264 track without re-encoding.
    private static func mux(video: URL, audio: URL, to out: URL) async -> Bool {
        let comp = AVMutableComposition()
        let va = AVURLAsset(url: video), aa = AVURLAsset(url: audio)
        guard let vt = try? await va.loadTracks(withMediaType: .video).first,
              let at = try? await aa.loadTracks(withMediaType: .audio).first,
              let vd = try? await va.load(.duration), let ad = try? await aa.load(.duration),
              let cv = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let ca = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { return false }
        do {
            try cv.insertTimeRange(CMTimeRange(start: .zero, duration: vd), of: vt, at: .zero)
            try ca.insertTimeRange(CMTimeRange(start: .zero, duration: CMTimeMinimum(vd, ad)), of: at, at: .zero)
        } catch { return false }
        guard let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough) else { return false }
        ex.outputURL = out
        ex.outputFileType = .mp4
        final class Box: @unchecked Sendable { let ex: AVAssetExportSession; init(_ e: AVAssetExportSession) { ex = e } }
        let box = Box(ex)
        await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in box.ex.exportAsynchronously { c.resume() } }
        } onCancel: { box.ex.cancelExport() }
        return box.ex.status == .completed
    }

    private static func frameImage(_ s: GameSession, t: TimeInterval, label: String) -> CGImage? {
        let view = ZStack(alignment: .topLeading) {
            Canvas { ctx, sz in
                MainActor.assumeIsolated { GameRenderer(s: s, now: t, dyingStart: s.dyingStart).draw(&ctx, size: sz) }
            }
            // small tags so a shared clip says what game and which stage it is
            HStack(spacing: 8) {
                tag(String(localized: "なぞってラン"), fill: Theme.coin)
                tag(label, fill: .white)
            }
            .padding(12)
        }
        .frame(width: size.width, height: size.height)
        .environment(\.layoutDirection, .leftToRight)
        let r = ImageRenderer(content: view)
        r.scale = 2
        return r.cgImage
    }

    private static func tag(_ text: String, fill: Color) -> some View {
        Text(text).font(Theme.font(16)).foregroundStyle(Theme.pencil).lineLimit(1)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 8).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.pencil, lineWidth: 2))
    }

    private static func pixelBuffer(_ img: CGImage, pool: CVPixelBufferPool?, size: CGSize) -> CVPixelBuffer? {
        guard let pool else { return nil }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
        guard let buf = pb else { return nil }
        CVPixelBufferLockBaseAddress(buf, [])
        defer { CVPixelBufferUnlockBaseAddress(buf, []) }
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                  bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        ctx.draw(img, in: CGRect(origin: .zero, size: size))
        return buf
    }
}

/// The iOS share sheet for the finished video (save to Photos, send, post).
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
