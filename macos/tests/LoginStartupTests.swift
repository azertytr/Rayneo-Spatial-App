import Foundation

@main struct LoginStartupTests {
    static func main() throws {
        let url = URL(fileURLWithPath: "/Users/test user/Applications/RayNeoSpatial.app")
        let data = try loginStartupData(appURL: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
        guard plist["RunAtLoad"] as? Bool == true else {
            fputs("FAIL startup must run at login\n", stderr); exit(1)
        }
        precondition(plist["Label"] as? String == "fr.bcit.rayneo-spatial.login")
        precondition(plist["ProgramArguments"] as? [String] == ["/usr/bin/open", "-a", url.path, "--args", "--startup"])
        precondition(plist["KeepAlive"] == nil)
        precondition(plist["UserName"] == nil)
        precondition(plist["ProcessType"] as? String == "Interactive")
        print("PASS 6 login agent assertions: escaped path, login-only, no restart loop or privileged user")
    }
}
