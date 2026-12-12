import Foundation

@main struct DisplayRefreshTests {
    static func check(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else { fputs("FAIL \(message)\n", stderr); exit(1) }
    }
    static func main() {
        check(selectedDisplayID([3, 2, 1], requested: 2) == 2, "selection survives reordering")
        check(selectedDisplayID([3, 1], requested: 2) == nil, "removed selection cannot become another source")
        check(selectedDisplayID([3, 1], requested: nil) == nil, "refresh cannot invent a selection")
        var state = DisplayRefreshState()
        let first = state.request()!
        for _ in 0..<1000 {
            check(state.request() == nil, "burst must coalesce while enumeration is in flight")
        }
        check(state.complete(first) == .retry, "discard obsolete snapshot and request one fresh enumeration")
        let second = state.request()!
        check(first != second, "retry must have a distinct token")
        check(state.complete(first) == .obsolete, "old completion must not affect retry")
        check(state.complete(second) == .apply, "fresh completion applies once")
        check(state.complete(second) == .obsolete, "duplicate completion ignored")
        let third = state.request()!
        state.invalidate()
        check(state.complete(third) == .obsolete, "native-desktop transition invalidates capture-source enumeration")
        let fourth = state.request()!
        check(fourth != third, "new enumeration cannot reuse invalidated token")
        check(state.complete(third) == .obsolete, "invalidated error cannot consume current request")
        check(state.complete(fourth) == .apply, "current result still applies after stale error")
        let fifth = state.request()!
        _ = state.request()
        state.invalidate()
        check(state.complete(fifth) == .obsolete, "invalidating a queued retry must not restart capture enumeration")
        let sixth = state.request()!
        check(state.complete(sixth) == .apply, "new request has no leaked queued retry")
        print("PASS display refresh: 1000-request burst coalesced; retry, duplicate, stale, invalidation and selection cases")
    }
}
