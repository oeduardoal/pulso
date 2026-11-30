enum ByteCounter {
    /// Bytes moved between two counter reads. Counters can reset (sleep, a VPN, an interface restart);
    /// a reset counts as nothing moved, never as a wrapped-around huge value.
    static func delta(_ current: UInt64, since previous: UInt64) -> UInt64 {
        current >= previous ? current - previous : 0
    }
}
