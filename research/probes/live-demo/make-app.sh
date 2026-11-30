#!/bin/zsh
# Bundle the demo binary as "Marginalia Demo.app" (metallib next to the executable, SwiftPM resource bundles copied in).
set -e
cd "$(dirname "$0")"
BIN=.build/out/Products/Release
APP="../Marginalia Demo.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp $BIN/MarginaliaDemo "$APP/Contents/MacOS/"
cp ../mlx.metallib "$APP/Contents/MacOS/"
for b in $BIN/*.bundle(N); do cp -R $b "$APP/Contents/Resources/"; cp -R $b "$APP/"; done
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MarginaliaDemo</string>
<key>CFBundleIdentifier</key><string>local.marginalia.demo</string>
<key>CFBundleName</key><string>Marginalia Demo</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1-demo</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PL
codesign --force --sign - --deep "$APP" 2>/dev/null || true
echo "built $APP"
