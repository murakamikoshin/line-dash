import XCTest
@testable import LineDashCore

final class NameTests: XCTestCase {
    func testRoundTrip() {
        for n in ["たろう", "ナゾッテ", "んんんんんんんん", "ヴヴヴヴヴヴヴヴ", "999999ー9", "Taro_2026", "__________", "A", "0",
                  "太郎", "龥龥龥龥", "힣힣힣힣", "たろA1", "Éric", "Иван", "ΑΩ", "々", "神ラン", "~~~~", "!"] {
            let c = NameCode.encode(n)
            XCTAssertNotNil(c, n)
            XCTAssertGreaterThan(c!, 0)
            XCTAssertEqual(c! >> 62, 0)
            XCTAssertEqual(NameCode.decode(c!), n)
        }
    }
    func testLimits() {
        XCTAssertNil(NameCode.encode(""))
        XCTAssertNil(NameCode.encode("   "))
        XCTAssertNil(NameCode.encode("あいうえおかきくけ"))
        XCTAssertNil(NameCode.encode("ABCDEFGHIJK"))
        XCTAssertNil(NameCode.encode("漢字五文字だ"))
        XCTAssertNil(NameCode.encode("😀"))
        XCTAssertNil(NameCode.encode("a\u{200B}b"))
        XCTAssertEqual(NameCode.clean(" た ろう "), "たろう")
        XCTAssertEqual(NameCode.decode(NameCode.encode("ＡＢＣ")!), "ABC")   // full width becomes half width
        XCTAssertEqual(NameCode.decode(NameCode.encode("か\u{3099}")!), "が")
    }
    func testBadContexts() {
        for c in [0, -1, 1, 42, Int.max, Int.min, 1 << 60, 2 << 60, 3 << 60, (1 << 60) | 178 * 179] { XCTAssertNil(NameCode.decode(c), "\(c)") }
        var seen = 0
        for i in 0..<20_000 {   // arbitrary values never crash, and what decodes re-encodes to itself
            let c = Int(truncatingIfNeeded: UInt64(i) &* 0x9E37_79B9_7F4A_7C15)
            if let n = NameCode.decode(c) { seen += 1; XCTAssertEqual(NameCode.encode(n), c) }
        }
        XCTAssertGreaterThan(seen, 0)
    }
    func testFilter() {
        XCTAssertFalse(NameFilter.isBad("たろう"))
        XCTAssertFalse(NameFilter.isBad("Taro_2026"))
        let w = NameFilter.ja[0]
        XCTAssertTrue(NameFilter.isBad(w))
        XCTAssertTrue(NameFilter.isBad(String(w.prefix(1)) + "." + String(w.dropFirst())))
        XCTAssertTrue(NameFilter.isBad(w.applyingTransform(.hiraganaToKatakana, reverse: false)!))
        XCTAssertTrue(NameFilter.isBad(NameFilter.enSubstrings[0].uppercased()))
    }
}
