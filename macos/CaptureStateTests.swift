import Foundation

@main struct CaptureStateTests {
    static func main() {
        var state = CaptureState()
        let first = state.beginStart()!
        _ = state.requestStop()
        precondition(state.completeStart(first) == false)
        precondition(state.phase == .stopping)
        let pendingStop = state.generation
        precondition(state.completeStop(pendingStop))
        precondition(state.phase == .stopped)
        let second = state.beginStart()!
        precondition(state.completeStart(second))
        let stopToken = state.requestStop()!
        precondition(!state.completeStop(second))
        precondition(state.completeStop(stopToken))
        precondition(state.phase == .stopped)
        let third = state.beginStart()!
        precondition(state.completeStart(third))
        let finalStop = state.requestStop()!
        precondition(state.completeStop(finalStop))
        var retry = CaptureState()
        let pending = retry.beginStart()!
        precondition(retry.beginStart() == nil)
        precondition(!retry.failStart(pending &+ 1))
        precondition(retry.failStart(pending))
        precondition(retry.requestStop() == nil)
        let active = retry.beginStart()!
        precondition(retry.completeStart(active))
        precondition(!retry.failStart(active))
        let failedStop = retry.requestStop()!
        precondition(retry.requestStop() == nil)
        precondition(retry.beginStart() == nil)
        precondition(retry.completeStop(failedStop, succeeded: false))
        precondition(retry.phase == .running)
        let successfulRetry = retry.requestStop()!
        precondition(!retry.completeStop(failedStop))
        precondition(retry.completeStop(successfulRetry))
        precondition(retry.phase == .stopped)
        print("PASS lifecycle: cancellation, stale completions, duplicate requests, start failure, stop retry")
        var bound = CaptureState()
        let binding = bound.beginStart(sourceID: 11)!
        guard bound.sourceID == 11 else {
            fputs("FAIL active source must be bound to capture, not mutable popup selection\n", stderr)
            exit(1)
        }
        precondition(bound.beginStart(sourceID: 22) == nil)
        precondition(bound.sourceID == 11)
        precondition(bound.completeStart(binding))
        let failed = bound.requestStop()!
        precondition(bound.completeStop(failed, succeeded: false))
        precondition(bound.sourceID == 11)
        let stopped = bound.requestStop()!
        precondition(bound.completeStop(stopped))
        precondition(bound.sourceID == nil)
        let starting = bound.beginStart(sourceID: 22)!
        precondition(bound.failStart(starting))
        precondition(bound.sourceID == nil)
        print("PASS source binding: duplicate start, failed stop, successful stop, start failure")
    }
}
