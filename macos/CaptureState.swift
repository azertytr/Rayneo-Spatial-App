import Foundation

struct CaptureState {
    enum Phase { case stopped, starting, running, stopping }
    private(set) var phase: Phase = .stopped
    private(set) var generation: UInt64 = 0
    private(set) var sourceID: UInt32?

    mutating func beginStart(sourceID: UInt32? = nil) -> UInt64? {
        guard phase == .stopped else { return nil }
        generation &+= 1
        phase = .starting
        self.sourceID = sourceID
        return generation
    }

    mutating func requestStop() -> UInt64? {
        guard phase == .running || phase == .starting else { return nil }
        generation &+= 1
        phase = .stopping
        return generation
    }

    mutating func completeStart(_ token: UInt64) -> Bool {
        guard token == generation, phase == .starting else { return false }
        phase = .running
        return true
    }

    mutating func failStart(_ token: UInt64) -> Bool {
        guard token == generation, phase == .starting else { return false }
        phase = .stopped
        sourceID = nil
        return true
    }

    mutating func completeStop(_ token: UInt64, succeeded: Bool = true) -> Bool {
        guard token == generation, phase == .stopping else { return false }
        phase = succeeded ? .stopped : .running
        if succeeded { sourceID = nil }
        return true
    }
}
