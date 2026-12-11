#!/bin/bash
# Builds NothingBuds.app (no Xcode project needed — just the Command Line Tools).
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
APP=build/NothingBuds.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/NothingBuds "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"   # ad-hoc sign so macOS lets it use Bluetooth
echo "Built $APP — run: open $APP"
