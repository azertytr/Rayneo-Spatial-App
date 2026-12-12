import Foundation

@main struct DisplayRouteTests {
    static func main() {
        let mac = DisplayCandidate(id: 1, builtIn: true, glasses: false)
        let gt = DisplayCandidate(id: 2, builtIn: false, glasses: true)
        let other = DisplayCandidate(id: 3, builtIn: false, glasses: false)
        guard glassesRoute([other, gt, mac]) == DisplayRoute(source: 1, output: 2) else {
            fputs("FAIL route must capture built-in screen and output to unique glasses\n", stderr); exit(1)
        }
        precondition(glassesRoute([]) == nil)
        precondition(glassesRoute([mac, other]) == nil)
        precondition(glassesRoute([gt, other]) == nil)
        precondition(glassesRoute([mac, gt, DisplayCandidate(id: 4, builtIn: false, glasses: true)]) == nil)
        precondition(glassesRoute([mac, gt, DisplayCandidate(id: 5, builtIn: true, glasses: false)]) == nil)
        precondition(glassesRoute([DisplayCandidate(id: 6, builtIn: true, glasses: true)]) == nil)
        print("PASS 7 display routing assertions: unique source/output, missing/ambiguous/same display rejected")
    }
}
