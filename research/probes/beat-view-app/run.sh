#!/bin/sh
# App-level checks for the beat view (second review, 2026-12-04): scroll to the cursor's line, meter choices after
# files are renamed or made again outside Marginalia, the window's least width, and renders of the panel's header and
# footer. Never builds the Marginalia app: it compiles main.swift + render.swift with the app's own AppModel, BeatModel,
# BeatView, FolderWatcher and Style sources against MarginaliaKit as built for marginalia-selftest.
#
#   sh research/probes/beat-view-app/run.sh [work-folder]
#
# Build MarginaliaKit first:
#   cd app && DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release \
#     --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/beats-build --product marginalia-selftest --disable-automatic-resolution
#
# Offscreen windows don't run animations, so BeatView is compiled from a copy with only `withAnimation` taken out of
# the scroll call. Windows are borderless, transparent and far off screen. The probe's own preferences domain is wiped
# before and after. ImageRenderer leaves ScrollView contents blank, so the renders show the header and footer only.
set -e
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)
src="$repo/app/Sources/Marginalia"
kit=/Volumes/ExtSSD/Claude/marginalia-build/beats-build/release
work=${1:-$(mktemp -d)}
mkdir -p "$work"
sed 's/DispatchQueue.main.async { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(t.row, anchor: .center) } }/DispatchQueue.main.async { proxy.scrollTo(t.row, anchor: .center) }/' \
  "$src/BeatView.swift" > "$work/BeatView-noanim.swift"
grep -q 'DispatchQueue.main.async { proxy.scrollTo(t.row, anchor: .center) }' "$work/BeatView-noanim.swift" \
  || { echo "BeatView's scroll call changed: update the sed line in run.sh"; exit 1; }
DEVELOPER_DIR=/Library/Developer/CommandLineTools swiftc -O -swift-version 5 -parse-as-library -D NEW -I "$kit" \
  "$here/main.swift" "$here/render.swift" "$src/AppModel.swift" "$src/BeatModel.swift" "$work/BeatView-noanim.swift" \
  "$src/FolderWatcher.swift" "$src/Style.swift" "$kit/MarginaliaKit.o" -lsqlite3 -o "$work/beatprobe" 2>&1 | grep -v "search path" || true
"$work/beatprobe" "$work/vault" "$work/out"
echo "renders: $work/out"
# The probe's (empty) preferences file: the probe wipes its domain, cfprefsd may still leave the file.
defaults delete beatprobe 2>/dev/null || true
rm -f "$HOME/Library/Preferences/beatprobe.plist"
