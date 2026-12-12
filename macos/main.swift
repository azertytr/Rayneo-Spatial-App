import AppKit
import ScreenCaptureKit
import CoreMedia
import CoreVideo
import QuartzCore


final class CaptureController: NSObject, SCStreamOutput, SCStreamDelegate {
    private var stream: SCStream?
    private let imageView = NSImageView()
    private let status = NSTextField(labelWithString: "Capture arrêtée. Cliquez sur Afficher dans mes GT.")
    private let popup = NSPopUpButton()
    private let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 900, height: 600), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    private var displays: [SCDisplay] = []
    private var lifecycle = CaptureState()
    private let frameLock = NSLock()
    private var framePending = false
    private lazy var imageContext = CIContext()
    private var displayRefresh = DisplayRefreshState()
    private var autoStart = CommandLine.arguments.contains("--start-on-glasses") || CommandLine.arguments.contains("--startup")
    private var reportedFrame = false

    private var loginAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/fr.bcit.rayneo-spatial.login.plist")
    }

    @objc private func enableLogin() {
        let bundle = Bundle.main.bundleURL
        let installed = bundle.deletingLastPathComponent().standardizedFileURL
        let userApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").standardizedFileURL
        guard bundle.pathExtension == "app",
              installed == URL(fileURLWithPath: "/Applications") || installed == userApps else {
            report("Copiez d'abord l'application dans Applications, puis réessayez.")
            return
        }
        do {
            try FileManager.default.createDirectory(at: loginAgentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try loginStartupData(appURL: bundle).write(to: loginAgentURL, options: .atomic)
            report("Démarrage activé pour la prochaine ouverture de session de cet utilisateur.")
        } catch { report("Activation impossible : \(error.localizedDescription)") }
    }

    @objc private func disableLogin() {
        do {
            if FileManager.default.fileExists(atPath: loginAgentURL.path) { try FileManager.default.removeItem(at: loginAgentURL) }
            report("Démarrage automatique désactivé pour les prochaines sessions.")
        } catch { report("Désactivation impossible : \(error.localizedDescription)") }
    }

    func reopen() {
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func candidates() -> [DisplayCandidate] {
        NSScreen.screens.compactMap { screen in
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { return nil }
            return DisplayCandidate(id: id, builtIn: CGDisplayIsBuiltin(id) != 0, glasses: screen.localizedName == "SmartGlasses")
        }
    }

    @objc private func screensChanged() {
        if autoStart { loadDisplays() }
    }

    private func report(_ message: String) {
        status.stringValue = message
        print(message)
        fflush(stdout)
    }

    @objc private func showOnGlasses() {
        let screens = NSScreen.screens
        let candidates = candidates()
        if desktopOnlyGlasses(candidates) != nil {
            report("Mode Mac mini : bureau macOS directement dans les GT. Aucune capture ni suivi de tête.")
            autoStart = false
            if lifecycle.phase != .stopped { stopCapture() }
            NSApp.hide(nil)
            return
        }
        guard let route = glassesRoute(candidates),
              let index = displays.firstIndex(where: { $0.displayID == route.source }),
              let output = screens.first(where: { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == route.output }) else {
            report("Connexion GT introuvable ou ambiguë. Branchez les lunettes, ouvrez le Mac et actualisez.")
            return
        }
        if lifecycle.phase != .stopped, lifecycle.sourceID != route.source {
            report("Arrêtez la capture avant de changer de source.")
            return
        }
        autoStart = false
        popup.selectItem(at: index)
        window.setFrame(output.visibleFrame.insetBy(dx: 20, dy: 20), display: true)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        print("ROUTE source=\(route.source) output=\(route.output) window=\(window.frame)")
        fflush(stdout)
        startCapture()
    }

    func launch() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        for (title, action) in [("Activer au démarrage de session", #selector(enableLogin)), ("Désactiver au démarrage de session", #selector(disableLogin))] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            appMenu.addItem(item)
        }
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quitter RayNeo Spatial", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        menu.addItem(appItem)
        NSApp.mainMenu = menu
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let root = NSStackView()
        root.orientation = .vertical
        root.spacing = 12
        root.edgeInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
        let row = NSStackView()
        popup.addItems(withTitles: ["Chargement des écrans…"])
        let refresh = NSButton(title: "Actualiser", target: self, action: #selector(loadDisplays))
        let start = NSButton(title: "Démarrer", target: self, action: #selector(startCapture))
        let stop = NSButton(title: "Arrêter", target: self, action: #selector(stopCapture))
        row.addArrangedSubview(popup); row.addArrangedSubview(refresh); row.addArrangedSubview(start); row.addArrangedSubview(stop)
        let glasses = NSButton(title: "Afficher dans mes GT", target: self, action: #selector(showOnGlasses))
        glasses.keyEquivalent = "\r"
        root.addArrangedSubview(glasses)
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true; imageView.layer?.backgroundColor = NSColor.black.cgColor
        imageView.heightAnchor.constraint(greaterThanOrEqualToConstant: 300).isActive = true
        imageView.widthAnchor.constraint(greaterThanOrEqualToConstant: 600).isActive = true
        root.addArrangedSubview(row); root.addArrangedSubview(status); root.addArrangedSubview(imageView)
        window.contentView = root; window.title = "RayNeo Spatial · Aperçu macOS"
        if let builtIn = NSScreen.screens.first(where: {
            guard let id = ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { return false }
            return CGDisplayIsBuiltin(id) != 0
        }) {
            let frame = builtIn.visibleFrame
            window.setFrameOrigin(NSPoint(x: frame.midX - window.frame.width / 2, y: frame.midY - window.frame.height / 2))
        } else { window.center() }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        loadDisplays()
        if !CommandLine.arguments.contains("--startup"), !UserDefaults.standard.bool(forKey: "loginPromptShown"),
           Bundle.main.bundleURL.deletingLastPathComponent().lastPathComponent == "Applications" {
            UserDefaults.standard.set(true, forKey: "loginPromptShown")
            let alert = NSAlert()
            alert.messageText = "Ouvrir RayNeo Spatial à chaque connexion ?"
            alert.informativeText = "Sur un Mac mini avec les GT comme seul écran, le bureau macOS reste affiché sans capture. Nécessite une session ouverte, pas de déverrouillage FileVault automatique."
            alert.addButton(withTitle: "Activer")
            alert.addButton(withTitle: "Pas maintenant")
            if alert.runModal() == .alertFirstButtonReturn { enableLogin() }
        }
    }

    @objc private func loadDisplays() {
        let currentCandidates = candidates()
        if desktopOnlyGlasses(currentCandidates) != nil {
            displayRefresh.invalidate()
            displays.removeAll()
            popup.removeAllItems()
            popup.addItem(withTitle: "Bureau GT natif · sans capture")
            report("GT seul écran : bureau macOS natif, sans capture. Cliquez sur Afficher dans mes GT pour masquer cette fenêtre.")
            if autoStart { showOnGlasses() }
            return
        }
        if autoStart, !currentCandidates.contains(where: { $0.glasses }) {
            displayRefresh.invalidate()
            report("Démarrage : attente des GT. Branchez-les ; aucune capture ne sera lancée sur un écran inconnu.")
            return
        }
        guard let refreshToken = displayRefresh.request() else { return }
        Task { @MainActor in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                switch displayRefresh.complete(refreshToken) {
                case .obsolete: return
                case .retry: loadDisplays(); return
                case .apply: break
                }
                let selection = popup.indexOfSelectedItem
                let selected = displays.indices.contains(selection) ? displays[selection].displayID : nil
                displays = content.displays
                popup.removeAllItems()
                for d in displays {
                    let name = NSScreen.screens.first(where: { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == d.displayID })?.localizedName ?? "Écran"
                    let label = "\(name) · \(Int(d.width)) × \(Int(d.height))"
                    popup.addItem(withTitle: label)
                }
                let retained = selectedDisplayID(displays.map(\.displayID), requested: selected)
                popup.selectItem(at: displays.firstIndex(where: { $0.displayID == retained }) ?? -1)
                if displays.isEmpty { popup.addItem(withTitle: "Aucun écran connecté") }
                status.stringValue = displays.isEmpty ? "Branchez un écran puis actualisez." : "Afficher dans mes GT : capture du Mac vers les lunettes. Ou sélectionnez une source puis Démarrer."
                if autoStart { showOnGlasses() }
            } catch {
                switch displayRefresh.complete(refreshToken) {
                case .obsolete: return
                case .retry: loadDisplays()
                case .apply: report("Display enumeration failed: \(error.localizedDescription)")
                }
            }
        }
    }

    @objc private func startCapture() {
        guard lifecycle.phase == .stopped else { return }
        guard popup.indexOfSelectedItem >= 0, popup.indexOfSelectedItem < displays.count,
              let displayID = selectedDisplayID(displays.map(\.displayID), requested: displays[popup.indexOfSelectedItem].displayID),
              let display = displays.first(where: { $0.displayID == displayID }) else {
            status.stringValue = "No valid explicitly selected display. Refresh and select one."; return
        }
        guard let token = lifecycle.beginStart(sourceID: displayID) else { return }
        Task { @MainActor in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let fresh = content.displays.first(where: { $0.displayID == display.displayID }) else { throw NSError(domain: "RayNeoSpatial", code: 1, userInfo: [NSLocalizedDescriptionKey: "Selected display disconnected"]) }
                guard lifecycle.generation == token, lifecycle.phase == .starting else {
                    _ = lifecycle.completeStop(lifecycle.generation)
                    status.stringValue = "Pending capture cancelled."
                    return
                }
                let excluded = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
                let filter = SCContentFilter(display: fresh, excludingApplications: excluded, exceptingWindows: [])
                guard let size = captureSize(width: Int(fresh.width), height: Int(fresh.height)) else {
                    throw NSError(domain: "RayNeoSpatial", code: 2, userInfo: [NSLocalizedDescriptionKey: "Dimensions de capture invalides"])
                }
                let config = SCStreamConfiguration()
                config.width = size.width
                config.height = size.height
                config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
                config.queueDepth = 3
                config.capturesAudio = false
                config.pixelFormat = kCVPixelFormatType_32BGRA
                let capture = SCStream(filter: filter, configuration: config, delegate: self)
                try capture.addStreamOutput(self, type: .screen, sampleHandlerQueue: DispatchQueue(label: "rayneo.capture.frames"))
                try await capture.startCapture()
                guard lifecycle.completeStart(token) else {
                    let stopping = lifecycle.generation
                    do {
                        try await capture.stopCapture()
                        _ = lifecycle.completeStop(stopping)
                        status.stringValue = "Pending capture cancelled."
                    } catch {
                        stream = capture
                        _ = lifecycle.completeStop(stopping, succeeded: false)
                        status.stringValue = "Cancellation failed; retry Stop: \(error.localizedDescription)"
                    }
                    return
                }
                stream = capture
                reportedFrame = false
                report("CAPTURE STARTED source=\(fresh.displayID) \(size.width)x\(size.height), 30 fps maximum. Suivi de tête non disponible.")
            } catch {
                if lifecycle.failStart(token) {
                    report("Capture did not start: \(error.localizedDescription)")
                } else if lifecycle.phase == .stopping, stream == nil {
                    _ = lifecycle.completeStop(lifecycle.generation)
                    status.stringValue = "Pending capture cancelled."
                }
            }
        }
    }

    @objc private func stopCapture() {
        guard let token = lifecycle.requestStop() else { return }
        guard let current = stream else {
            status.stringValue = "Cancelling pending capture…"
            return
        }
        Task { @MainActor in
            do {
                try await current.stopCapture()
                if lifecycle.completeStop(token) {
                    self.stream = nil
                    status.stringValue = "Capture stopped."
                }
            } catch {
                if lifecycle.completeStop(token, succeeded: false) {
                    status.stringValue = "Stop failed; retry Stop: \(error.localizedDescription)"
                }
            }
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let rawStatus = attachments.first?[.status] as? Int,
              SCFrameStatus(rawValue: rawStatus) == .complete,
              let buffer = sampleBuffer.imageBuffer else { return }
        frameLock.lock()
        guard !framePending else { frameLock.unlock(); return }
        framePending = true
        frameLock.unlock()
        let ci = CIImage(cvImageBuffer: buffer)
        let cg = imageContext.createCGImage(ci, from: ci.extent)
        DispatchQueue.main.async {
            defer { self.frameLock.lock(); self.framePending = false; self.frameLock.unlock() }
            guard self.stream === stream, self.lifecycle.phase == .running, let cg else { return }
            self.imageView.image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
            if !self.reportedFrame {
                self.reportedFrame = true
                print("FIRST FRAME PRESENTED \(cg.width)x\(cg.height)")
                fflush(stdout)
            }
        }
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            guard self.stream === stream else { return }
            if self.lifecycle.phase == .running { _ = self.lifecycle.requestStop() }
            _ = self.lifecycle.completeStop(self.lifecycle.generation)
            self.stream = nil
            self.status.stringValue = "Capture stopped: \(error.localizedDescription)"
        }
    }
}

if CommandLine.arguments.contains("--selftest") {
    let ids: [UInt32] = [11, 22]
    precondition(selectedDisplayID(ids, requested: 22) == 22)
    precondition(selectedDisplayID(ids, requested: nil) == nil)
    precondition(selectedDisplayID(ids, requested: 99) == nil)
    print("PASS explicit display selection, rejects missing/stale IDs")
    print("NOTE head tracking unavailable: no verified macOS GT IMU transport")
} else if CommandLine.arguments.contains("--list-hid") {
    exit(runHIDDiagnostics())
} else if CommandLine.arguments.contains("--list-displays") {
    let semaphore = DispatchSemaphore(value: 0)
    Task {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            if content.displays.isEmpty { print("No available displays") }
            for d in content.displays { print("\(d.displayID)\t\(d.width)x\(d.height)") }
        } catch { fputs("Display enumeration failed: \(error.localizedDescription)\n", stderr) }
        semaphore.signal()
    }
    semaphore.wait()
} else {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let controller = CaptureController()
    let delegate = AppDelegate(controller: controller)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller: CaptureController
    init(controller: CaptureController) { self.controller = controller }
    func applicationDidFinishLaunching(_ notification: Notification) { controller.launch() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller.reopen()
        return true
    }
}
