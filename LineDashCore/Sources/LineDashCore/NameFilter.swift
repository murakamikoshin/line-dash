import Foundation

/// NG words for the ranking name (same lists and steps as 弾幕メーカー's ngwords).
public enum NameFilter {
    static let ja: [String] = ["しね", "ころす", "ころせ", "じさつ", "じがい", "死ね", "殺す", "殺せ", "殺し", "自殺", "自害", "氏ね", "きちがい", "気違い", "基地外", "ちょん", "がいじ", "こじき", "乞食", "いんもう", "ちんこ", "ちんぽ", "まんこ", "せっくす", "えろ", "おなにー", "れいぷ", "ふぇら", "ちかん", "痴漢", "強姦", "性交", "http", "www.", "らいん", "line", "でぃすこ", "ついったー", "@"]
    static let enSubstrings: [String] = ["fuck", "nigger", "faggot", "motherfucker", "http", "www."]
    static let enWords: Set<String> = ["fuck", "fucking", "shit", "bitch", "cunt", "whore", "slut", "dick", "cock", "pussy", "asshole", "nigger", "nigga", "faggot", "fag", "retard", "tranny", "chink", "spic", "rape", "rapist", "porn", "porno", "nazi", "hitler", "kys", "suicide", "molest"]
    private static let leet: [Character: Character] = ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"]

    /// width, case and kana unified; invisible characters removed
    static func normalize(_ s: String) -> String {
        let nfkc = s.precomposedStringWithCompatibilityMapping.lowercased()
        var out = String.UnicodeScalarView()
        for u in nfkc.unicodeScalars {
            if u.properties.generalCategory == .format || u.properties.isVariationSelector || [0x115F, 0x1160, 0x3164, 0xFFA0, 0x034F].contains(u.value) { continue }
            if (0x30A1...0x30F6).contains(u.value), let h = Unicode.Scalar(u.value - 0x60) { out.append(h) } else { out.append(u) }
        }
        return String(out)
    }

    public static func isBad(_ name: String) -> Bool {
        let base = normalize(name)
        let squeezed = String(base.filter { $0.isLetter || $0.isNumber })
        if ja.contains(where: { squeezed.contains($0) || base.contains($0) }) { return true }
        let l = String(base.map { leet[$0] ?? $0 })
        let latin = String(l.filter { ("a"..."z").contains($0) })
        if enSubstrings.contains(where: { latin.contains($0) || base.contains($0) }) { return true }
        return l.split(whereSeparator: { !("a"..."z").contains($0) }).contains { enWords.contains(String($0)) }
    }
}
