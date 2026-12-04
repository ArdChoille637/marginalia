// Speed bar for the suggested meter: detection on a poem's opening plus the scan of the stanza on show, as the beat
// view's background task does it (BeatDocument.reading with an empty cache, then MeterScanner.scan), on research/25's
// two 40-line development passages. The index is loaded apart; five timed runs each, each with a fresh cache.
import Foundation
import MarginaliaKit

let passages = CommandLine.arguments[1]
let sc = MeterScanner(dictionary: try PronouncingDictionary(indexURL: URL(fileURLWithPath: PronouncingDictionary.defaultIndexPath)))
var worst = 0.0
for name in ["andromeda-40", "whitman-40"] {
  let body = try String(contentsOfFile: "\(passages)/\(name).txt", encoding: .utf8)
  let text = "# \(name)\n\n" + body
  let doc = BeatDocument(text)
  let caret = NSRange(location: (text as NSString).length - 2, length: 0)
  _ = sc.scanPassage(["warm up the dictionary pages"], choice: .plain)
  for run in 1...5 {
    let t0 = DispatchTime.now().uptimeNanoseconds
    let r = doc.reading(selection: caret, choices: [:], scanner: sc, cache: BeatSuggestionCache())
    let scans = sc.scan(r, pinned: [:]) ?? []
    let ms = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
    worst = max(worst, ms)
    print(String(format: "%@ run %d: %.1f ms, %d lines detected, %d scanned, call %@", name, run,
                 ms, r.suggestion?.opening.filter { !$0.isEmpty }.count ?? 0, scans.count, r.suggestion?.call.label ?? "nil"))
  }
  // With the call in the cache (typing elsewhere, moving the cursor): the scan alone.
  var cache = BeatSuggestionCache()
  let first = doc.reading(selection: caret, choices: [:], scanner: sc, cache: cache)
  if let s = first.suggestion { cache.keep(s.call, for: s.opening) }
  let t0 = DispatchTime.now().uptimeNanoseconds
  let r = doc.reading(selection: caret, choices: [:], scanner: sc, cache: cache)
  _ = sc.scan(r, pinned: [:])
  print(String(format: "%@ cached call (no detection: %@): %.1f ms", name, r.detected ? "no" : "yes",
               Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6))
}
print(String(format: "slowest detection + scan: %.1f ms (bar: under 250 ms) %@", worst, worst < 250 ? "PASS" : "FAIL"))
exit(worst < 250 ? 0 : 1)
