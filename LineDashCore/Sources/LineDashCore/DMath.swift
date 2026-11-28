// Deterministic math, a line-for-line copy of `M` in prototype/engine.js.
// Only + - * / and sqrt (IEEE exact) are used, written in the same order as the JS, so V8, JavaScriptCore
// and this Swift code produce the same bits on every device. Never call Foundation's sin/cos/... in the simulation.

public enum DMath {
    static let S1 = -1.66666666666666324348e-01, S2 = 8.33333333332248946124e-03, S3 = -1.98412698298579493134e-04
    static let S4 = 2.75573137070700676789e-06, S5 = -2.50507602534068634195e-08, S6 = 1.58969099521155010221e-10
    static let C1 = 4.16666666666666019037e-02, C2 = -1.38888888888741095749e-03, C3 = 2.48015872894767294178e-05
    static let C4 = -2.75573143513906633035e-07, C5 = 2.08757232129817482790e-09, C6 = -1.13596475577881948265e-11
    static let INVPIO2 = 6.36619772367581382433e-01, P1 = 1.57079632673412561417e+00
    static let P2 = 6.07710050630396597660e-11, P3 = 2.02226624871116645580e-21

    @inline(__always) static func ksin(_ x: Double) -> Double {
        let z = x * x, v = z * x
        let r = S2 + z * (S3 + z * (S4 + z * (S5 + z * S6)))
        return x + v * (S1 + z * r)
    }
    @inline(__always) static func kcos(_ x: Double) -> Double {
        let z = x * x
        let r = z * (C1 + z * (C2 + z * (C3 + z * (C4 + z * (C5 + z * C6)))))
        let hz = 0.5 * z, w = 1 - hz
        return w + (((1 - w) - hz) + z * r)
    }
    @inline(__always) static func red(_ x: Double) -> (k: Double, r: Double) {
        let k = (x * INVPIO2 + 0.5).rounded(.down)
        return (k, ((x - k * P1) - k * P2) - k * P3)
    }
    /// JS `((k%4)+4)%4` for an integral double k.
    @inline(__always) static func quadrant(_ k: Double) -> Int {
        let m = k.truncatingRemainder(dividingBy: 4)   // same sign as k, like JS %
        let n = (m + 4).truncatingRemainder(dividingBy: 4)
        return Int(n)
    }
    public static func sin(_ x: Double) -> Double {
        if x.isNaN || x.isInfinite { return .nan }
        let q = red(x)
        switch quadrant(q.k) {
        case 0: return ksin(q.r)
        case 1: return kcos(q.r)
        case 2: return -ksin(q.r)
        default: return -kcos(q.r)
        }
    }
    public static func cos(_ x: Double) -> Double {
        if x.isNaN || x.isInfinite { return .nan }
        let q = red(x)
        switch quadrant(q.k) {
        case 0: return kcos(q.r)
        case 1: return -ksin(q.r)
        case 2: return -kcos(q.r)
        default: return ksin(q.r)
        }
    }
    public static func tan(_ x: Double) -> Double { sin(x) / cos(x) }

    static let AH: [Double] = [4.63647609000806093515e-01, 7.85398163397448278999e-01, 9.82793723247329054082e-01, 1.57079632679489655800e+00]
    static let AL: [Double] = [2.26987774529616870924e-17, 3.06161699786838301793e-17, 1.39033110312309984516e-17, 6.12323399573676603587e-17]
    static let T0 = 3.33333333333329318027e-01, T1 = -1.99999999998764832476e-01, T2 = 1.42857142725034663711e-01
    static let T3 = -1.11111104054623557880e-01, T4 = 9.09088713343650656196e-02, T5 = -7.69187620504482999495e-02
    static let T6 = 6.66107313738753120669e-02, T7 = -5.83357013379057348645e-02, T8 = 4.97687799461593236017e-02
    static let T9 = -3.65315727442169155270e-02, T10 = 1.62858201153657823623e-02

    public static func atan(_ x0: Double) -> Double {
        if x0.isNaN { return .nan }
        let neg = x0 < 0
        var x = neg ? -x0 : x0
        var id: Int
        if x >= 7.378697629483821e19 { let z = AH[3] + AL[3]; return neg ? -z : z }
        if x < 0.4375 {
            if x < 3.725290298461914e-9 { return x0 }
            id = -1
        } else if x < 1.1875 {
            if x < 0.6875 { id = 0; x = (2 * x - 1) / (2 + x) } else { id = 1; x = (x - 1) / (x + 1) }
        } else if x < 2.4375 { id = 2; x = (x - 1.5) / (1 + 1.5 * x) } else { id = 3; x = -1 / x }
        let z = x * x, w = z * z
        let s1 = z * (T0 + w * (T2 + w * (T4 + w * (T6 + w * (T8 + w * T10)))))
        let s2 = w * (T1 + w * (T3 + w * (T5 + w * (T7 + w * T9))))
        if id < 0 { let r = x - x * (s1 + s2); return neg ? -r : r }
        let r = AH[id] - ((x * (s1 + s2) - AL[id]) - x)
        return neg ? -r : r
    }
    static let PI = 3.1415926535897931160e+00, PILO = 1.2246467991473531772e-16, PIO2 = 1.5707963267948965580e+00
    public static func atan2(_ y: Double, _ x: Double) -> Double {
        if x.isNaN || y.isNaN { return .nan }
        if y == 0 { return x >= 0 ? 0 : PI }
        if x == 0 { return y > 0 ? PIO2 : -PIO2 }
        let z = atan(Swift.abs(y / x))
        if x > 0 { return y > 0 ? z : -z }
        return y > 0 ? PI - (z - PILO) : (z - PILO) - PI
    }
    static let LN2H = 6.93147180369123816490e-01, LN2L = 1.90821492927058770002e-10
    static let L1 = 6.666666666666735130e-01, L2 = 3.999999999940941908e-01, L3 = 2.857142874366239149e-01
    static let L4 = 2.222219843214978396e-01, L5 = 1.818357216161805012e-01, L6 = 1.531383769920937332e-01, L7 = 1.479819860511658591e-01
    public static func log(_ x0: Double) -> Double {
        if x0.isNaN || x0 < 0 { return .nan }
        if x0 == 0 { return -.infinity }
        if x0 == .infinity { return .infinity }
        var x = x0, k = 0.0
        while x >= 1.4142135623730951 { x *= 0.5; k += 1 }
        while x < 0.7071067811865476 { x *= 2; k -= 1 }
        let f = x - 1, s = f / (2 + f), z = s * s, w = z * z
        let t1 = w * (L2 + w * (L4 + w * L6)), t2 = z * (L1 + w * (L3 + w * (L5 + w * L7)))
        let R = t2 + t1, hf = 0.5 * f * f
        return k * LN2H - ((hf - (s * (hf + R) + k * LN2L)) - f)
    }
    public static func hypot(_ a: Double, _ b: Double) -> Double { (a * a + b * b).squareRoot() }
}
