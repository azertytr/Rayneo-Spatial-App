import Foundation

struct CaptureSize: Equatable {
    let width: Int
    let height: Int
}

func captureSize(width: Int, height: Int) -> CaptureSize? {
    guard width >= 2, height >= 2 else { return nil }
    let scale = min(1.0, 1920.0 / Double(width), 1080.0 / Double(height))
    let targetWidth = Int((Double(width) * scale).rounded(.down)) / 2 * 2
    let targetHeight = Int((Double(height) * scale).rounded(.down)) / 2 * 2
    guard targetWidth >= 2, targetHeight >= 2 else { return nil }
    return CaptureSize(width: targetWidth, height: targetHeight)
}
