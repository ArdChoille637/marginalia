#!/bin/sh
# Reviews 5 and 6: main-thread time to open, and to leave after an edit, a 2,000-line poem with 200 marks (plain
# ASCII, with ’ and —, marked up on every line, and handed over as an NSString).
#   sh research/probes/beat-view-app/writer-marks/timing/run.sh [work-folder]
# Build MarginaliaKit first (as for ../run.sh). The program is named beat-time-r5 so its preferences domain
# (BeatModel saves whether the panel is open) is its own; it is deleted afterwards.
set -e
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../../../.." && pwd)
src="$repo/app/Sources/Marginalia"
kit=/Volumes/ExtSSD/Claude/marginalia-build/beats-build/release
work=${1:-$(mktemp -d)}
DEVELOPER_DIR=/Library/Developer/CommandLineTools swiftc -O -swift-version 5 -I "$kit" \
  "$here/main.swift" "$here/../AppModelStub.swift" "$src/BeatModel.swift" "$src/BeatView.swift" "$src/Style.swift" \
  "$kit/MarginaliaKit.o" -lsqlite3 -o "$work/beat-time-r5"
status=0
"$work/beat-time-r5" || status=$?
defaults delete beat-time-r5 2>/dev/null || true
rm -f "$HOME/Library/Preferences/beat-time-r5.plist"
exit $status
