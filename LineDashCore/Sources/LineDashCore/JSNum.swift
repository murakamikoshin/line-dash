// Small helpers that reproduce JavaScript number semantics exactly (rounding, int32 bit ops, the seeded rng).

public enum JS {
    /// Math.round: rounds half up (toward +infinity), exact for every double.
    @inline(__always) public static func round(_ x: Double) -> Double {
        if !x.isFinite { return x }
        let f = x.rounded(.down)
        return x - f >= 0.5 ? f + 1 : f
    }
    /// ToInt32 of a double (truncate, then wrap modulo 2^32).
    @inline(__always) public static func toInt32(_ x: Double) -> Int32 {
        if !x.isFinite { return 0 }
        let t = x.rounded(.towardZero)
        let m = t.truncatingRemainder(dividingBy: 4294967296)   // exact
        let u = m < 0 ? m + 4294967296 : m
        return Int32(bitPattern: UInt32(u))
    }
    @inline(__always) public static func clamp(_ v: Double, _ a: Double, _ b: Double) -> Double { v < a ? a : (v > b ? b : v) }
    @inline(__always) public static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    /// Math.max / Math.min for two non-NaN numbers.
    @inline(__always) public static func max(_ a: Double, _ b: Double) -> Double { a > b ? a : b }
    @inline(__always) public static func min(_ a: Double, _ b: Double) -> Double { a < b ? a : b }
    /// JS `x || d` for numbers: 0 and NaN fall back to d.
    @inline(__always) public static func or(_ x: Double, _ d: Double) -> Double { (x == 0 || x.isNaN) ? d : x }
    @inline(__always) public static func sign(_ x: Double) -> Double { x > 0 ? 1 : (x < 0 ? -1 : x) }

    /// Stable sort by key, like Array.prototype.sort((a,b)=>key(a)-key(b)) in modern engines (stable merge sort).
    public static func stableSort<T>(_ a: inout [T], by key: (T) -> Double) {
        if a.count < 2 { return }
        var src = a, dst = a
        var width = 1
        let n = a.count
        while width < n {
            var i = 0
            while i < n {
                let mid = Swift.min(i + width, n), hi = Swift.min(i + 2 * width, n)
                var l = i, r = mid, k = i
                while l < mid && r < hi {
                    // take from the right only when strictly smaller (keeps equal keys in order)
                    if key(src[r]) - key(src[l]) < 0 { dst[k] = src[r]; r += 1 } else { dst[k] = src[l]; l += 1 }
                    k += 1
                }
                while l < mid { dst[k] = src[l]; l += 1; k += 1 }
                while r < hi { dst[k] = src[r]; r += 1; k += 1 }
                i += 2 * width
            }
            swap(&src, &dst)
            width *= 2
        }
        a = src
    }
}

/// The engine's seeded generator (mulberry32), identical to `rng` in engine.js.
public final class RNG {
    var seed: Int32
    public init(_ seed: Double) { self.seed = JS.toInt32(seed) }
    public func next() -> Double {
        seed = seed &+ 0x6D2B79F5
        let s = UInt32(bitPattern: seed)
        var t = Int32(bitPattern: s ^ (s >> 15)) &* (1 | seed)
        let tu = UInt32(bitPattern: t)
        t = (t &+ (Int32(bitPattern: tu ^ (tu >> 7)) &* (61 | t))) ^ t
        let u = UInt32(bitPattern: t)
        return Double(u ^ (u >> 14)) / 4294967296
    }
}
