import Foundation

@main struct CaptureSizingTests {
    static func main() {
        let large = captureSize(width: 3840, height: 2160)
        guard large == CaptureSize(width: 1920, height: 1080) else {
            fputs("FAIL capture must be bounded to GT 1920x1080, not source Retina resolution\n", stderr)
            exit(1)
        }
        precondition(captureSize(width: 1280, height: 800) == CaptureSize(width: 1280, height: 800))
        precondition(captureSize(width: 1080, height: 1920) == CaptureSize(width: 606, height: 1080))
        precondition(captureSize(width: 3024, height: 1964) == CaptureSize(width: 1662, height: 1080))
        precondition(captureSize(width: 0, height: 1080) == nil)
        precondition(captureSize(width: 1920, height: -1) == nil)
        precondition(captureSize(width: 1, height: 1) == nil)
        precondition(captureSize(width: 8000, height: 2) == nil)
        print("PASS 8 capture sizing assertions: bounded, aspect-preserving, even, no upscale, invalid rejected")
    }
}
