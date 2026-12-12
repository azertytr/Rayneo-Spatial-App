#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
APP=build/RayNeoSpatial.app
mkdir -p "$APP/Contents/MacOS"
swiftc -O -warnings-as-errors -framework AppKit -framework ScreenCaptureKit \
  -framework CoreMedia -framework CoreVideo -framework QuartzCore -framework IOKit \
  macos/main.swift macos/CaptureState.swift macos/HIDDiagnostics.swift macos/GTProtocol.swift macos/DisplayRoute.swift macos/CaptureSizing.swift \
  -o "$APP/Contents/MacOS/RayNeoSpatial"
cp macos/Info.plist "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist"
"$APP/Contents/MacOS/RayNeoSpatial" --selftest
swiftc -warnings-as-errors macos/CaptureState.swift macos/CaptureStateTests.swift -o build/capture-state-tests
build/capture-state-tests
swiftc -warnings-as-errors macos/GTProtocol.swift macos/tests/GTProtocolTests.swift -o build/gt-protocol-tests
build/gt-protocol-tests
swiftc -warnings-as-errors macos/DisplayRoute.swift macos/tests/DisplayRouteTests.swift -o build/display-route-tests
build/display-route-tests
swiftc -warnings-as-errors macos/CaptureSizing.swift macos/tests/CaptureSizingTests.swift -o build/capture-sizing-tests
build/capture-sizing-tests
printf 'Built %s\n' "$APP"
