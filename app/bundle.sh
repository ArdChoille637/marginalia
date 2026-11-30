#!/bin/zsh
# Build Marginalia.app from the release build (see Package.swift for the build command).
set -e
cd "$(dirname "$0")"
SCRATCH=/Volumes/ExtSSD/Claude/marginalia-build/app-build
BIN=$SCRATCH/release
APP=/Volumes/ExtSSD/Claude/marginalia-build/Marginalia.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/Marginalia" "$APP/Contents/MacOS/"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Marginalia</string>
<key>CFBundleIdentifier</key><string>local.marginalia.app</string>
<key>CFBundleName</key><string>Marginalia</string>
<key>CFBundleDisplayName</key><string>Marginalia</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PL
codesign --force --sign - "$APP" 2>/dev/null || true
echo "built $APP"
