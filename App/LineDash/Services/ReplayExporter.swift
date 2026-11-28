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
    static func export(stage: Int, pens: [Pt?], skinHex: UInt32?, progress: @escaping (Double) -> Void) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nazotterun-replay-\(stage + 1).mp4")
        try? FileManager.default.removeItem(at: url)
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
        s.skinHex = skinHex
        s.resize(size)
        s.startReplay(stage: stage, pens: pens)
        let total = pens.count / 2 + fps * 2          // two engine steps per video frame, plus the confetti
        var t0 = 1_000.0
        s.tick(t0)
        var overFrames = 0
        var lastFrame = 0
        for k in 0..<total {
            t0 += 1.0 / Double(fps)
            s.tick(t0)
            if s.phase == .over { overFrames += 1; if overFrames > fps { break } }
            try Task.checkCancellation()   // the player left the result card
            guard writer.status == .writing else { throw writer.error ?? CancellationError() }   // e.g. the app went to the background
            let img: CGImage? = autoreleasepool { frameImage(s, t: t0) }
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
        progress(1)
        return url
    }

    private static func frameImage(_ s: GameSession, t: TimeInterval) -> CGImage? {
        let view = ZStack(alignment: .topLeading) {
            Canvas { ctx, sz in
                MainActor.assumeIsolated { GameRenderer(s: s, now: t, dyingStart: s.dyingStart).draw(&ctx, size: sz) }
            }
            // a small title tag so a shared clip says what game it is
            Text("なぞってラン").font(Theme.font(16)).foregroundStyle(Theme.pencil)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.coin))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.pencil, lineWidth: 2))
                .padding(12)
        }
        .frame(width: size.width, height: size.height)
        let r = ImageRenderer(content: view)
        r.scale = 2
        return r.cgImage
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
