import Foundation

/// 32-bit FNV-1a hash of a UTF-8 string.
func fnv1a32(_ text: String) -> UInt32 {
    var hash: UInt32 = 2_166_136_261
    for byte in text.utf8 {
        hash ^= UInt32(byte)
        hash = hash &* 16_777_619
    }
    return hash
}

/// Small deterministic generator: xorshift32 seeded from FNV-1a.
struct SeededRandom: Sendable {
    private(set) var state: UInt32

    init(seed: UInt32) {
        state = seed == 0 ? 0x9E37_79B9 : seed
    }

    init(_ text: String) {
        self.init(seed: fnv1a32(text))
    }

    mutating func nextUInt32() -> UInt32 {
        var x = state
        x ^= x << 13
        x ^= x >> 17
        x ^= x << 5
        state = x
        return x
    }

    /// A number in [0, 1).
    mutating func next() -> Double {
        Double(nextUInt32()) / 4_294_967_296.0
    }

    /// A number in [-1, 1).
    mutating func signed() -> Double {
        next() * 2 - 1
    }

    mutating func range(_ lo: Double, _ hi: Double) -> Double {
        lo + (hi - lo) * next()
    }
}
