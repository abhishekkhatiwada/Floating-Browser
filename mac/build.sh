#!/bin/zsh
# Builds FloatBrowser.app into ~/Applications
set -e
cd "$(dirname "$0")"
APP="$HOME/Applications/FloatBrowser.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
swiftc -O -swift-version 5 main.swift -o "$APP/Contents/MacOS/FloatBrowser" -framework Cocoa -framework WebKit
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>FloatBrowser</string>
  <key>CFBundleDisplayName</key><string>FloatBrowser</string>
  <key>CFBundleIdentifier</key><string>local.floatbrowser</string>
  <key>CFBundleExecutable</key><string>FloatBrowser</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF
codesign --force --deep -s - "$APP"
echo "Built $APP"
