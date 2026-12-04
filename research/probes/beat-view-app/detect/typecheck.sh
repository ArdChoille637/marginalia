#!/bin/sh
# Typechecks the Marginalia app's own sources (swiftc -typecheck: no build, no bundle) against this branch's
# MarginaliaKit module (KIT: the release folder of a marginalia-selftest build) and the build kit's MarginaliaEngine and
# MLX modules and module maps (beats-build).
#   KIT=<release folder> sh research/probes/beat-view-app/detect/typecheck.sh
set -e
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../../.." && pwd)
kit=${KIT:?set KIT to the release folder holding MarginaliaKit.swiftmodule}
B=/Volumes/ExtSSD/Claude/marginalia-build/beats-build
L=/Volumes/ExtSSD/Claude/marginalia-build/local/mlx-swift
mods=$(mktemp -d)
trap 'rm -rf "$mods"' EXIT
cp -R "$kit/MarginaliaKit.swiftmodule" "$mods/"   # this branch's MarginaliaKit, found before the kit's older one
extra=""
for m in $(find $B/checkouts $L/Source -name module.modulemap 2>/dev/null | grep -v Benchmarks | grep -v swift-syntax); do
  extra="$extra -Xcc -fmodule-map-file=$m -Xcc -I$(dirname $m)"
done
for m in $B/out/Intermediates.noindex/GeneratedModuleMaps/*.modulemap; do extra="$extra -Xcc -fmodule-map-file=$m"; done
cd "$repo/app"
DEVELOPER_DIR=/Library/Developer/CommandLineTools swiftc -typecheck -swift-version 5 -I "$mods" -I $B/release $extra Sources/Marginalia/*.swift 2>&1 \
  | grep -v "search path" || true
echo "typecheck done (errors, if any, are above)"
