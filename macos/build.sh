#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
APP=build/RayNeoSpatial.app
mkdir -p "$APP/Contents/MacOS"
for ARCH in arm64 x86_64; do
  swiftc -target "$ARCH-apple-macosx14.0" -O -warnings-as-errors \
    -framework AppKit -framework ScreenCaptureKit -framework CoreMedia \
    -framework CoreVideo -framework QuartzCore -framework IOKit \
    macos/main.swift macos/CaptureState.swift macos/HIDDiagnostics.swift \
    macos/GTProtocol.swift macos/DisplayRoute.swift macos/CaptureSizing.swift macos/LoginStartup.swift macos/DisplayRefreshState.swift \
    -o "build/RayNeoSpatial-$ARCH"
done
lipo -create build/RayNeoSpatial-arm64 build/RayNeoSpatial-x86_64 -output "$APP/Contents/MacOS/RayNeoSpatial"
cp macos/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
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
swiftc -warnings-as-errors macos/DisplayRoute.swift macos/tests/DesktopModeTests.swift -o build/desktop-tests
build/desktop-tests
swiftc -warnings-as-errors macos/LoginStartup.swift macos/tests/LoginStartupTests.swift -o build/login-tests
build/login-tests
swiftc -warnings-as-errors macos/DisplayRefreshState.swift macos/tests/DisplayRefreshTests.swift -o build/display-refresh-tests
build/display-refresh-tests
printf 'Built %s\n' "$APP"
