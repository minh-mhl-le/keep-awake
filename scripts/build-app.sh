#!/bin/zsh
set -euo pipefail

ROOT_DIR=${0:A:h:h}
cd "$ROOT_DIR"
swift build -c release --product KeepAwake
BIN_DIR=$(swift build -c release --show-bin-path)
APP="$ROOT_DIR/dist/Keep Awake.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN_DIR/KeepAwake" "$APP/Contents/MacOS/KeepAwake"
/usr/bin/clang -std=c11 -Wall -Wextra -O2 "$ROOT_DIR/Helper/main.c" -o "$ROOT_DIR/dist/KeepAwakeHelper"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>KeepAwake</string>
<key>CFBundleIdentifier</key><string>com.minh.keepawake</string>
<key>CFBundleName</key><string>Keep Awake</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
/usr/bin/codesign --force --sign - "$APP"
/usr/bin/codesign --verify --strict "$APP"
print "Built $APP"
