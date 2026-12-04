#!/bin/sh
# Detection wired into the beat view (DECISIONS 2026-12-04, "Only when confident"). Three programs, none of them the
# Marginalia app:
#   detect-harness  drives the real BeatModel and BeatView sources (stub AppModel from ../writer-marks) on a temporary
#                   folder: the suggestion, "Use this meter", the writer's choice winning, clearing it, free verse,
#                   marks and the hidden-marks note under a suggestion, nothing stored;
#   detect-speed    detection + scan of research/25's two 40-line passages, as the background task does it (bar 250 ms);
#   detect-time-r5  the review-5/6 main-thread timing probe (../writer-marks/timing/main.swift) built under this name
#                   (bar 50 ms).
# Each program's preferences domain is its own name (detect-…) and is deleted afterwards; no other domain is touched.
#
#   KIT=<release folder with MarginaliaKit.o> sh research/probes/beat-view-app/detect/run.sh [work-folder]
# Build MarginaliaKit first, e.g.:
#   cd app && DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release \
#     --scratch-path <scratch> --product marginalia-selftest --disable-automatic-resolution
set -e
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../../.." && pwd)
src="$repo/app/Sources/Marginalia"
kit=${KIT:-/Volumes/ExtSSD/Claude/marginalia-build/beats-build/release}
work=${1:-$(mktemp -d)}
mkdir -p "$work"
cc() { DEVELOPER_DIR=/Library/Developer/CommandLineTools swiftc -O -swift-version 5 -I "$kit" "$@" "$kit/MarginaliaKit.o" -lsqlite3 2>&1 | grep -v "search path" || true; }
cc "$here/main.swift" "$here/../writer-marks/AppModelStub.swift" "$src/BeatView.swift" "$src/BeatModel.swift" "$src/Style.swift" -o "$work/detect-harness"
cc "$here/speed.swift" -o "$work/detect-speed"
cc "$here/../writer-marks/timing/main.swift" "$here/../writer-marks/AppModelStub.swift" "$src/BeatModel.swift" "$src/BeatView.swift" "$src/Style.swift" -o "$work/detect-time-r5"
status=0
echo "== detect-harness"; "$work/detect-harness" || status=1
echo "== detect-speed"; "$work/detect-speed" "$repo/research/probes/scansion-fixes/passages" || status=1
echo "== detect-time-r5 (main thread, panel closed)"; "$work/detect-time-r5" || status=1
for d in detect-harness detect-speed detect-time-r5; do
  defaults delete "$d" 2>/dev/null || true
  rm -f "$HOME/Library/Preferences/$d.plist"
done
exit $status
