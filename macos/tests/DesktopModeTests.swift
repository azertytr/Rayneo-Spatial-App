import Foundation

@main struct DesktopModeTests {
    static func main() {
        let gt = DisplayCandidate(id: 2, builtIn: false, glasses: true)
        guard desktopOnlyGlasses([gt]) == 2 else {
            fputs("FAIL Mac mini with only GT must use native desktop, not self-capture\n", stderr)
            exit(1)
        }
        precondition(desktopOnlyGlasses([]) == nil)
        precondition(desktopOnlyGlasses([gt, gt]) == nil)
        precondition(desktopOnlyGlasses([DisplayCandidate(id: 1, builtIn: true, glasses: false), gt]) == nil)
        precondition(desktopOnlyGlasses([DisplayCandidate(id: 3, builtIn: false, glasses: false)]) == nil)
        print("PASS 5 desktop-only assertions: GT-only native desktop; no guessed/ambiguous route")
    }
}
