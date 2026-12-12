func selectedDisplayID(_ ids: [UInt32], requested: UInt32?) -> UInt32? {
    guard let requested, ids.contains(requested) else { return nil }
    return requested
}

// Main-thread state: one accepted enumeration and one coalesced retry.
struct DisplayRefreshState {
    enum Completion { case apply, retry, obsolete }
    private var generation: UInt64 = 0
    private var active: UInt64?
    private var pending = false

    mutating func request() -> UInt64? {
        guard active == nil else { pending = true; return nil }
        generation += 1
        active = generation
        return generation
    }

    mutating func complete(_ token: UInt64) -> Completion {
        guard active == token else { return .obsolete }
        active = nil
        if pending { pending = false; return .retry }
        return .apply
    }

    mutating func invalidate() {
        active = nil
        pending = false
    }
}
