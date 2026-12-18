#!/usr/bin/env bash
# Builds CTRL-See.app (a menu bar app) from the Swift package.
# Usage: ./build-app.sh        -> ./build/CTRL-See.app
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --arch arm64 --arch x86_64

BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/CTRLSee"
APP="build/CTRL-See.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/CTRLSee"
cp Info.plist "$APP/Contents/Info.plist"

# Ad-hoc sign so it runs locally. For public distribution, sign with a
# Developer ID certificate and notarize (see README).
codesign --force --sign - "$APP"

echo "Built $APP"
