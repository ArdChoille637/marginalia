#!/bin/sh
# Checks the app's code against docs/ENCRYPTION-READY.md (the rules a script can check).
# Usage: sh tools/check-encryption-ready.sh [repo root]   (default: the repo this script is in)
# Exit 0 = ready; exit 1 = something to look at (each problem printed with file:line and the rule).
# Covers the app and its engine (app/Sources/Marginalia, MarginaliaKit, MarginaliaEngine), not the
# command-line research tools, which print on purpose.

root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
src="$root/app/Sources"
dirs="$src/Marginalia $src/MarginaliaKit $src/MarginaliaEngine"
fail=0
say() { echo "$1"; fail=1; }

# Rule 1 + 7: no storage outside the folder, no logs.
grep -rnE 'applicationSupportDirectory|cachesDirectory|temporaryDirectory|NSTemporaryDirectory|"/tmp|os_log|Logger\(|\bprint\(|debugPrint\(|NSLog\(' $dirs 2>/dev/null |
  grep -v '^[^:]*:[0-9]*: *//' | while IFS= read -r l; do echo "rule 1/7 (writing kept or logged outside the folder): $l"; done | grep . && fail=1

# Rule 6: SQLite is opened only by AppDatabase.
grep -rn 'sqlite3_open' $dirs 2>/dev/null | grep -v '/AppDatabase.swift:' |
  while IFS= read -r l; do echo "rule 6 (own SQLite connection): $l"; done | grep . && fail=1

# Rule 4: files are written only by the folder's door (Workspace), the database, the dictionary index builder,
# and the metrics export the writer asks for in Settings (a save panel).
grep -rnE '\.write\(to:|createFile\(|FileHandle\(forWriting|FileHandle\(forUpdating' $dirs 2>/dev/null |
  grep -vE '/Workspace.swift:|/AppDatabase.swift:|/Pronounce.swift:[0-9]+: *public func writeIndex|/SettingsView.swift:[0-9]+:.*metricsCSV' |
  while IFS= read -r l; do echo "rule 4 (file written outside Workspace): $l"; done | grep . && fail=1

# Rule 8: nothing new that remembers titles.
grep -rnE 'noteNewRecentDocument|NSUserActivity|CSSearchableItem|userActivity\(' $dirs 2>/dev/null |
  while IFS= read -r l; do echo "rule 8 (remembers titles): $l"; done | grep . && fail=1

# Rule 2: preference keys. Every key must be on this list of look-and-behaviour switches. A new key means
# checking it holds no text or file name, then adding it here.
allowed='theme fontName fontSize lineHeight columnWidth focusMode typewriter spellingUnderlines loudness normalCount beatsShown folderPath lastFile'
keys=$( { sed -n '/^enum Pref/,/^}/p' "$src/Marginalia/Style.swift" | grep -oE '= *"[A-Za-z0-9_.]+"' | grep -oE '"[^"]+"';
          grep -rhoE 'forKey: *"[^"]+"' $dirs 2>/dev/null | grep -oE '"[^"]+"'; } | tr -d '"' | sort -u)
for k in $keys; do
  case " $allowed " in *" $k "*) ;; *) say "rule 2 (preference key not on the list; check it holds no text or file name): $k";; esac
done

# Known leaks the sweep will fix (listed, not failures).
echo "known (for the sweep): folderPath and lastFile in preferences; window restoration; Spotlight; Obsidian's cache"
if [ $fail -eq 0 ]; then echo "ENCRYPTION-READY: OK"; else echo "ENCRYPTION-READY: PROBLEMS ABOVE"; fi
exit $fail
