import Foundation

struct DisplayCandidate {
    let id: UInt32
    let builtIn: Bool
    let glasses: Bool
}

struct DisplayRoute: Equatable {
    let source: UInt32
    let output: UInt32
}

func desktopOnlyGlasses(_ candidates: [DisplayCandidate]) -> UInt32? {
    guard candidates.count == 1, let display = candidates.first,
          display.glasses, !display.builtIn else { return nil }
    return display.id
}

func glassesRoute(_ candidates: [DisplayCandidate]) -> DisplayRoute? {
    let sources = candidates.filter { $0.builtIn }
    let outputs = candidates.filter { $0.glasses }
    guard sources.count == 1, outputs.count == 1,
          sources[0].id != outputs[0].id else { return nil }
    return DisplayRoute(source: sources[0].id, output: outputs[0].id)
}
