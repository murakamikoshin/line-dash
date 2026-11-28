import XCTest
@testable import LineDashCore

/// The Swift port must reproduce the JS prototype bit for bit (fixtures: prototype/check/make_fixtures.js).
final class FixtureTests: XCTestCase {
    func lines(_ name: String) throws -> [[Substring]] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/" + name, withExtension: "txt"))
        return try String(contentsOf: url).split(separator: "\n").map { $0.split(separator: " ") }
    }
    func d(_ s: Substring) -> Double { Double(bitPattern: UInt64(s, radix: 16)!) }
    func hex(_ v: Double) -> String { let s = String(v.bitPattern, radix: 16); return String(repeating: "0", count: 16 - s.count) + s }

    func testDMath() throws {
        var bad = 0
        for l in try lines("dmath") {
            let x = d(l[0]), y = d(l[1]), lg = d(l[2])
            let got = [DMath.sin(x), DMath.cos(x), DMath.tan(x), DMath.atan2(y, x), DMath.log(lg), DMath.hypot(x, y)]
            for (k, v) in got.enumerated() where hex(v) != l[3 + k] {
                bad += 1
                if bad < 10 { XCTFail("dmath fn\(k) x=\(x) y=\(y) l=\(lg): got \(hex(v)) want \(l[3 + k])") }
            }
        }
        XCTAssertEqual(bad, 0)
    }

    func testCourses() throws {
        for l in try lines("courses") {
            let label = String(l[0])
            var cfg: GameConfig
            if label == "custom7" {
                cfg = .stage(7); cfg.pitMul = 0; cfg.courseSpec = Stages.courseSpec("car", "jump+ice", 8, 2)
            } else {
                cfg = label.hasPrefix("endless") ? .endless(seed: Double(label.dropFirst(7))!) : .stage(Int(label.dropFirst(5))!)
            }
            let got = FixtureHash.course(Builder.buildCourse(cfg))
            XCTAssertEqual(got, l[1...].joined(separator: " "), label)
        }
    }

    func testTraces() throws {
        let all = try lines("traces")
        let quick = ProcessInfo.processInfo.environment["LD_FULL"] == nil
        var n = 0
        for l in all {
            let kind = l[0]
            if quick && kind == "stage" && Int(l[1])! % 4 != 0 { continue }   // a quarter of the stages unless LD_FULL=1
            n += 1
            if kind == "rival" {
                let i = Int(l[1])!
                let got = FixtureHash.rival(stage: i)
                XCTAssertEqual(got, l[4...].joined(separator: " "), "rival \(i)")
            } else {
                let cfg: GameConfig = kind == "endless" ? .endless(seed: Double(l[1])!) : .stage(Int(l[1])!)
                let got = FixtureHash.trace(cfg, String(l[2]), Double(l[3])!)
                XCTAssertEqual(got, l[4...].joined(separator: " "), "\(kind) \(l[1]) \(l[2])")
            }
        }
        XCTAssertGreaterThan(n, 50)
    }

    func testOutOfRangeStageDoesNotCrash() {
        let g = Game(.stage(999))
        XCTAssertFalse(g.c.secs.isEmpty)
    }
}
