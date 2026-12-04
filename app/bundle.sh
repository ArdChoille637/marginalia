#!/bin/zsh
# Build Marginalia.app from the release build (see Package.swift for the build command).
set -e
cd "$(dirname "$0")"
SCRATCH=/Volumes/ExtSSD/Claude/marginalia-build/app-build
BIN=$SCRATCH/release
APP=/Volumes/ExtSSD/Claude/marginalia-build/Marginalia.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/Marginalia" "$APP/Contents/MacOS/"
# MLX GPU shaders (prebuilt). Kept under Resources (MLX looks in ../Resources/mlx-swift_Cmlx.bundle/...):
# a .metallib in Contents/MacOS counts as unsigned code and breaks signing.
MB="$APP/Contents/Resources/mlx-swift_Cmlx.bundle/Contents/Resources"; mkdir -p "$MB"
cp /Volumes/ExtSSD/Claude/marginalia-build/mlx.metallib "$MB/default.metallib"
for b in "$BIN"/*.bundle(N); do cp -R "$b" "$APP/Contents/Resources/"; done   # SwiftPM resources (Bundle.module checks Contents/Resources first; nothing in the bundle root, or signing fails)
# Pronouncing dictionary for the beat view (CMUdict, BSD-style licence: its notice ships with the app).
CMU=/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict
cp "$CMU/cmudict.idx" "$APP/Contents/Resources/cmudict.idx"
cp "$CMU/LICENSE" "$APP/Contents/Resources/CMUdict-LICENSE.txt"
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
# Stable local identity (login keychain), so macOS privacy grants (ExtSSD access) survive rebuilds.
# Falls back to ad-hoc if the certificate is missing.
if security find-certificate -c "Marginalia Local Signing" >/dev/null 2>&1; then
  codesign --force --sign "Marginalia Local Signing" "$APP"
else
  echo "warning: Marginalia Local Signing not found; ad-hoc signing" >&2; codesign --force --sign - "$APP"
fi
echo "built $APP"
