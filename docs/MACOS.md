# macOS: native GT capture preview

This experimental `macos-port` branch preserves the Windows implementation. Its macOS application is a desktop-capture preview, **not a spatial desktop**. Head tracking, virtual monitors and world-locked rendering are not implemented.

## Build and check

Tested configuration: Apple Silicon M3 Max, macOS 27.2.1, Swift 6.4.2 via Xcode Command Line Tools. The bundle requires macOS 27. No third-party packages, drivers or full Xcode installation are needed for this Swift target.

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

Tests do not exercise ScreenCaptureKit callbacks, optical output, permission prompts, live sensor data or quaternion fusion. Build outputs are ignored by Git. This is a local development bundle, not Developer ID signed or notarized for distribution.

## One-click GT mode

1. Connect the GT over USB-C and keep the MacBook display open. Use an extended desktop, not display mirroring.
2. Launch the app and allow Screen Recording if macOS asks. Display enumeration itself can require permission.
3. Click **Afficher dans mes GT** (or press Return). The app requires one built-in screen and exactly one screen named `SmartGlasses`, selects the built-in desktop as the source, fits its preview window inside the glasses' visible desktop, and starts capture.
4. **Arrêter** ends capture. **Actualiser**, the source picker and **Démarrer** remain available for manual capture.

Explicit opt-in startup shortcut:

```sh
open build/RayNeoSpatial.app --args --start-on-glasses
```

Launch arguments apply when starting a new process; an already-running instance may ignore them. If GT detection is missing or ambiguous, the app reports the problem rather than guessing another display. It does not configure the display topology or change privacy settings. The automatic route uses the connected display name, not HID identity; other hardware names are not automatically recognized. Screen availability is refreshed by **Actualiser**; automatic hot-plug recovery is not implemented.

The window normally opens on the built-in screen. The GT button moves the app's own window directly, without macOS Accessibility automation. The preview excludes the application's windows to prevent recursive feedback. It does not stabilize the desktop when you turn your head.

## Capture performance and safety

- Capture is bounded to a 1920 × 1080 box at a requested maximum of 30 fps. Aspect ratio is preserved to even-pixel rounding, with no upscaling. This avoids converting full-resolution Retina frames when the GT output cannot display that detail.
- BGRA pixels are requested explicitly; audio capture is disabled.
- Incomplete/idle ScreenCaptureKit frames are ignored. One reusable Core Image context converts frames; at most one main-thread image update is pending, dropping intermediate frames instead of accumulating latency.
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
