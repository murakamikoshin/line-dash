import Foundation

/// A ranking name packed into the 64-bit `context` of a Game Center score (no server needed).
/// Bits 60–61: the alphabet (1 kana + digits, up to 8; 2 any script below, up to 4; 3 A–Z a–z 0–9, up to 10).
/// Bits 0–59: the characters, base-N, first character lowest; 0 = end. Bits 62–63 are always 0, so the value is positive.
/// 0 (a score sent without a name, or by 1.0.0) = no name.
/// The tables below are part of the saved format: never reorder or remove, or old names change.
public enum NameCode {
    public static let maxKana = 8, maxAny = 4, maxLatin = 10

    private static let kana: [Character] = {
        var a = (0x3041...0x3093).map { UInt32($0) }                       // ぁ–ん (83)
        a += (0x30A1...0x30F4).map { UInt32($0) }                          // ァ–ヴ (84)
        var c = a.compactMap { Unicode.Scalar($0).map(Character.init) }
        c += Array("ー0123456789")                                          // + 11 = 178
        return c
    }()
    private static let latin: [Character] = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_")   // 63
    /// ranges of one-unit characters: CJK, Hangul, kana, ASCII, Latin, Cyrillic, Greek (32,766 in all)
    private static let anyRanges: [ClosedRange<UInt32>] = [
        0x4E00...0x9FFF, 0xAC00...0xD7A3, 0x3041...0x3096, 0x30A1...0x30FC, 0x3005...0x3005,
        0x21...0x7E, 0xC0...0x17F, 0x410...0x44F, 0x391...0x3A1, 0x3A3...0x3C9,
    ]
    private static func anyIndex(_ c: Character) -> UInt64? {
        guard c.unicodeScalars.count == 1, let v = c.unicodeScalars.first?.value else { return nil }
        var base: UInt64 = 1
        for r in anyRanges {
            if r.contains(v) { return base + UInt64(v - r.lowerBound) }
            base += UInt64(r.count)
        }
        return nil
    }
    private static func anyChar(_ i: UInt64) -> Character? {
        var rest = i
        guard rest >= 1 else { return nil }
        rest -= 1
        for r in anyRanges {
            if rest < UInt64(r.count) { return Unicode.Scalar(r.lowerBound + UInt32(rest)).map(Character.init) }
            rest -= UInt64(r.count)
        }
        return nil
    }
    private static let kanaIndex = Dictionary(uniqueKeysWithValues: kana.enumerated().map { ($1, UInt64($0 + 1)) })
    private static let latinIndex = Dictionary(uniqueKeysWithValues: latin.enumerated().map { ($1, UInt64($0 + 1)) })

    /// spaces removed, one canonical form per character
    public static func clean(_ s: String) -> String {
        String(s.precomposedStringWithCompatibilityMapping.filter { !$0.isWhitespace })
    }

    private static func pack(_ cs: [Character], base: UInt64, max: Int, mode: UInt64, index: (Character) -> UInt64?) -> Int? {
        guard !cs.isEmpty, cs.count <= max else { return nil }
        var v: UInt64 = 0
        for c in cs.reversed() {
            guard let i = index(c) else { return nil }
            v = v * base + i
        }
        return Int(v | mode << 60)
    }

    /// nil: too long, or a character that cannot be packed
    public static func encode(_ name: String) -> Int? {
        let cs = Array(clean(name))
        return pack(cs, base: 64, max: maxLatin, mode: 3) { latinIndex[$0] }
            ?? pack(cs, base: 179, max: maxKana, mode: 1) { kanaIndex[$0] }
            ?? pack(cs, base: 32768, max: maxAny, mode: 2, index: anyIndex)
    }

    /// nil: no name (or not a value written by `encode`)
    public static func decode(_ context: Int) -> String? {
        guard context > 0 else { return nil }
        let u = UInt64(context), mode = u >> 60
        var v = u & ((1 << 60) - 1), out = ""
        let base: UInt64, max: Int
        let char: (UInt64) -> Character?
        switch mode {
        case 1: base = 179; max = maxKana; char = { $0 >= 1 && $0 <= UInt64(kana.count) ? kana[Int($0 - 1)] : nil }
        case 2: base = 32768; max = maxAny; char = anyChar
        case 3: base = 64; max = maxLatin; char = { $0 >= 1 && $0 <= UInt64(latin.count) ? latin[Int($0 - 1)] : nil }
        default: return nil
        }
        while v > 0 {
            guard out.count < max, let c = char(v % base) else { return nil }
            out.append(c)
            v /= base
        }
        return out.isEmpty || encode(out) != context ? nil : out   // only the canonical form
    }
}
