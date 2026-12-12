import Foundation

func loginStartupData(appURL: URL) throws -> Data {
    try PropertyListSerialization.data(fromPropertyList: [
        "Label": "fr.bcit.rayneo-spatial.login",
        "ProgramArguments": ["/usr/bin/open", "-a", appURL.path, "--args", "--startup"],
        "RunAtLoad": true,
        "ProcessType": "Interactive"
    ], format: .xml, options: 0)
}
