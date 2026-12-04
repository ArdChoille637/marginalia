#!/bin/sh
# Writer's stress marks (DECISIONS 2026-12-04, "This line only"): a harness that drives the real BeatModel on a
# temporary folder (a stand-in AppModel with only what BeatModel reads), checks the marks go into the folder database
# and come back, and draws the line views with ImageRenderer. Never builds the Marginalia app: it compiles main.swift
# and AppModelStub.swift with the app's BeatView, BeatModel and Style sources against MarginaliaKit as built for
# marginalia-selftest. ImageRenderer can't draw ScrollView contents or Steppers, so the panel render shows the header
# and footer only (the Stepper as a placeholder).
#
#   sh research/probes/beat-view-app/writer-marks/run.sh [work-folder]
#
# Build MarginaliaKit first:
#   cd app && DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release \
#     --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/beats-build --product marginalia-selftest --disable-automatic-resolution
set -e
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../../.." && pwd)
src="$repo/app/Sources/Marginalia"
kit=/Volumes/ExtSSD/Claude/marginalia-build/beats-build/release
work=${1:-$(mktemp -d)}
mkdir -p "$work/renders"
DEVELOPER_DIR=/Library/Developer/CommandLineTools swiftc -O -swift-version 5 -I "$kit" \
  "$here/main.swift" "$here/AppModelStub.swift" "$here/review5.swift" "$here/review6.swift" "$here/review7.swift" "$src/BeatView.swift" "$src/BeatModel.swift" "$src/Style.swift" \
  "$kit/MarginaliaKit.o" -lsqlite3 -o "$work/beat-harness"
status=0
"$work/beat-harness" "$work/renders" || status=$?
echo "renders: $work/renders"
# The harness's own preferences domain (BeatModel saves whether the panel is open).
defaults delete beat-harness 2>/dev/null || true
rm -f "$HOME/Library/Preferences/beat-harness.plist"
exit $status
