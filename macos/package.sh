#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
sh macos/build.sh
mkdir -p dist
STAGE=$(mktemp -d "${TMPDIR:-$HOME/.hermes/cache/scratch}/rayneo-package.XXXXXX")
trap 'rmdir "$STAGE" 2>/dev/null || true' EXIT
# Preserve the staged deliverable on failure; never remove an arbitrary tree.
mkdir "$STAGE/volume"
ditto build/RayNeoSpatial.app "$STAGE/volume/RayNeoSpatial.app"
cp macos/INSTALLER-LIRE.txt "$STAGE/volume/INSTALLER-LIRE.txt"
cp LICENSE "$STAGE/volume/LICENSE.txt"
ln -s /Applications "$STAGE/volume/Applications"
OUTPUT="dist/RayNeo-Spatial-0.2.1-universal.dmg"
if [ -e "$OUTPUT" ]; then
  printf 'Refusing to overwrite %s\n' "$OUTPUT" >&2
  exit 1
fi
hdiutil create -volname 'RayNeo Spatial 0.2.1' -srcfolder "$STAGE/volume" -format UDZO "$OUTPUT"
hdiutil verify "$OUTPUT"
printf 'Installer: %s\nStaging: %s\n' "$OUTPUT" "$STAGE"
