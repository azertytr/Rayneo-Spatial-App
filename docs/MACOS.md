# macOS: native GT capture preview

This experimental `macos-port` branch preserves the Windows implementation. Its macOS application is a desktop-capture preview, **not a spatial desktop**. Head tracking, virtual monitors and world-locked rendering are not implemented.

## Build and check

Tested runtime: Apple Silicon M3 Max, macOS 27.2.1, Swift 6.4.2 via Xcode Command Line Tools. The universal bundle builds arm64 and x86_64 with a macOS 14.0 deployment target. Intel, Mac mini and older macOS runtime behavior remain untested. No third-party packages, drivers or full Xcode installation are needed for this Swift target.

```sh
sh macos/build.sh
open build/RayNeoSpatial.app
```

The build uses Swift optimization (`-O`) and treats warnings as errors. It checks bundle metadata and runs:

- The production executable's explicit display-selection self-test.
- Production capture lifecycle tests: cancellation, stale completions, duplicate requests, failures, stop retry and active-source binding.
- 16 assertions against the GT protocol decoder with synthetic reports, not live IMU data.
- 7 display-routing assertions, rejecting missing, ambiguous or identical source/output displays.
- 8 capture-size assertions, covering aspect ratio, bounded resolution, even dimensions, no upscaling and invalid inputs.
- 5 single-display assertions: GT-only native desktop, rejecting unknown/ambiguous configurations.
- 6 login-agent assertions: exact app path including spaces, login-only execution, no shell, privileged user or restart loop.
- Display-refresh state tests: a synthetic 1,000-request burst coalesces into one retry, stale/duplicate callbacks are ignored, invalidation cancels queued retries and source identity survives reordering without selecting a removed display.

Tests do not exercise ScreenCaptureKit callbacks, optical output, permission prompts, live sensor data or quaternion fusion. Build outputs are ignored by Git. This is a local development bundle, not Developer ID signed or notarized for distribution.

## Installable app, Mac mini and login startup

Run `sh macos/package.sh` to produce `dist/RayNeo-Spatial-0.2.1-universal.dmg`. The image contains the universal app, an Applications shortcut, the license and [French installation instructions](../macos/INSTALLER-LIRE.txt). The packager refuses to overwrite an existing DMG. Drag the app into Applications, eject the image, then launch the installed copy. Signature is ad hoc only; there is no Developer ID identity or notarization. Gatekeeper can block downloaded copies; use the per-app Privacy & Security approval only if provenance is trusted, never disable system protection globally.

On first installed launch, choose **Activer** to enable startup. The app menu also has enable/disable actions. Activation writes only `~/Library/LaunchAgents/fr.bcit.rayneo-spatial.login.plist`, using `/usr/bin/open -a <installed-app-path> --args --startup` with RunAtLoad. It takes effect at the next login; no launchd job is bootstrapped and no logout/reboot is performed by the app. Moving the app requires re-enabling startup from the new installed location. Disabling removes this specific plist for future sessions; it does not quit the running app. No login item is installed on the development Mac by building or packaging.

**Mac mini with GT as its sole display:** the glasses are the physical DisplayPort display, not a headless Mac. If the unique screen is named `SmartGlasses`, the app uses the native macOS desktop directly and never captures the same screen into itself. At login it hides its window, leaving the ordinary desktop visible; click its Dock icon to reopen controls. In this mode screen-capture permission is not requested by display loading. The ordinary desktop works without this app; this is startup management, not a virtual monitor or spatial renderer. A video-capable USB-C/Thunderbolt cable/port and working GT video detection are prerequisites.

Startup waits for a screen-configuration notification if GT is not yet attached. Once successfully routed, automatic hot-plug recovery is not implemented. Unknown display names are not guessed. FileVault/pre-login output is controlled by firmware/macOS and the hardware link; the app starts only after login and cannot guarantee these screens are visible. Do not disable FileVault or authentication. Initial Mac setup may still require a temporary conventional display. Actual Mac mini cold boot/login, startup registration and sole-display optical output need hardware acceptance testing.

## One-click GT mode

1. Connect the GT over USB-C and keep the MacBook display open. Use an extended desktop, not display mirroring.
2. Launch the app and allow Screen Recording if macOS asks. Display enumeration itself can require permission.
3. Click **Afficher dans mes GT** (or press Return). The app requires one built-in screen and exactly one screen named `SmartGlasses`, selects the built-in desktop as the source, fits its preview window inside the glasses' visible desktop, and starts capture.
4. **Arrêter** ends capture. **Actualiser**, the source picker and **Démarrer** remain available for manual capture.

Explicit opt-in startup shortcut:

```sh
open build/RayNeoSpatial.app --args --start-on-glasses
```

Launch arguments apply when starting a new process; an already-running instance may ignore them. If GT detection is missing or ambiguous, the app reports the problem rather than guessing another display. It does not configure the display topology or change privacy settings. The automatic route uses the connected display name, not HID identity; other hardware names are not automatically recognized. **Actualiser** refreshes capture sources; login startup also observes display changes until first routing.

The window normally opens on the built-in screen. The GT button moves the app's own window directly, without macOS Accessibility automation. The preview excludes the application's windows to prevent recursive feedback. It does not stabilize the desktop when you turn your head.

## Capture performance and safety

- Capture is bounded to a 1920 × 1080 box at a requested maximum of 30 fps. Aspect ratio is preserved to even-pixel rounding, with no upscaling. This avoids converting full-resolution Retina frames when the GT output cannot display that detail.
- BGRA pixels are requested explicitly; audio capture is disabled.
- Incomplete/idle ScreenCaptureKit frames are ignored. One reusable Core Image context is initialized lazily on the first frame conversion, rather than at launch in GT-only desktop mode; at most one main-thread image update is pending, dropping intermediate frames instead of accumulating latency.
- Concurrent display-refresh requests are coalesced, with at most one accepted enumeration plus one queued retry. Switching to native-desktop/waiting mode invalidates prior callbacks. Refresh preserves a selected display by identity only while it remains available; late results/errors cannot overwrite newer accepted state. Automatic startup is consumed only after a valid route is found.
- Generation tokens reject stale lifecycle completions and old stream frames/errors. Cancellation finishes cleanup before another start; failed Stop can be retried.
- Active source identity belongs to the capture lifecycle, not the mutable popup selection. Selecting another item cannot silently reroute a running capture.

These are implementation limits and test results, **not a measured CPU, memory, latency or sustained-fps improvement**. Real callback behavior and repeated Start/Stop still need a live validation.

## Read-only GT diagnostic

```sh
build/RayNeoSpatial.app/Contents/MacOS/RayNeoSpatial --list-hid
```

This snapshots IOHID properties for the upstream GT VID `0x3941` / PID `0xaf50`. It does not open devices, write commands, enable the IMU or request Screen Recording. Zero matches is not proof of incompatibility.

Hardware observation on 2026-12-12: macOS detected an active extended `SmartGlasses` display, 1920 × 1080 at 120 Hz, and a `RayNeo AR Glasses` HID interface from `RayNeo Co.Ltd.` with the expected VID/PID. An earlier check without the connected glasses returned zero matches. Neither observation establishes live sensor reading.

`GTProtocol.swift` mirrors `src/imu/gt_protocol.cpp`: raw little-endian fields, acknowledgements, optional leading report-ID framing and rejection of nonfinite values. This is a decoder, not a sensor reader; no axis mapping or pose estimate is claimed. No AirPin code or DLL is included.

The `--list-displays` CLI uses ScreenCaptureKit and can invoke privacy handling. Do not use it as an unattended test.

## Validation and remaining work

- Local optimized build and software tests passed. The owner reported seeing the earlier capture preview. This is not a validation of the latest automatic routing or its optical output.
- The newest app was not restarted during this update. No Accessibility, TCC or display-topology setting was changed.
- No HID/IMU transport, sensor calibration, fusion, recentering or pose-driven renderer exists. No claim of GT head-tracking compatibility is made.
- No virtual display creation. Windows Parsec VDD and Direct3D cannot be used directly on macOS.
- Only Apple system frameworks are used for the macOS target. No new package dependency was introduced; upstream Windows dependencies were not security-audited here.
- Older macOS versions and Intel Macs are not validated. Windows test suites were not run on this Mac.

Next: validate GT output and repeated capture Start/Stop on hardware; implement and verify actual 66/99 HID reports; then port fusion/calibration invariants and add a pose-driven Metal renderer. Independent virtual desktops come later.

The Apache-2.0 license and upstream notices remain applicable.
