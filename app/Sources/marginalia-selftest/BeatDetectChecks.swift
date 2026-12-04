import Foundation
import MarginaliaKit

/// The beat view's suggested meter (DECISIONS 2026-12-04, "Only when confident"): with no writer's choice for a poem,
/// detection on the poem's opening names a meter only when sure and the passage on show is scanned with it; otherwise
/// plain stress and the reason. The writer's choice always wins, and nothing is stored. Development passages only
/// (research/27's development works, as in the "Sure meter for a passage" checks, and lines written here); never the
/// research/27 test set. Needs the real CMUdict index; skipped without ExtSSD.
func beatDetectChecks(tmp: URL) throws {
  let index = PronouncingDictionary.defaultIndexPath
  guard FileManager.default.fileExists(atPath: index) else { print("\nSuggested meter: skipped (no CMUdict index)"); return }
  print("\nSuggested meter (beat view, detection wired)")
  let sc = MeterScanner(dictionary: try PronouncingDictionary(indexURL: URL(fileURLWithPath: index)))
  let ulysses = ["It little profits that an idle king,", "By this still hearth, among these barren crags,",
                 "Match’d with an aged wife, I mete and dole", "Unequal laws unto a savage race,",
                 "That hoard, and sleep, and feed, and know not me."]
  let riders = ["Black Riders came from the sea.", "There was clang and clang of spear and shield,", "And clash and clash of hoof and heel,",
                "Wild shouts and the wave of hair", "In the rush upon the wind:", "Thus the ride of Sin."]
  let gilpin = ["John Gilpin's spouse said to her dear:", "Though wedded we have been", "These twice ten tedious years, yet we",
                "No holiday have seen."]
  let iam5 = BeatChoice.meter(Meter(.iambic, feet: 5))
  func at(_ text: String, _ s: String) -> NSRange { NSRange(location: (text as NSString).range(of: s).location, length: 0) }
  func same(_ a: [LineScan], _ b: [LineScan]) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { x, y in
      x.scan == y.scan && x.meter == y.meter && x.feet == y.feet && x.cost == y.cost && x.deviations == y.deviations
        && x.stanzaBreak == y.stanzaBreak && x.stanza == y.stanza && x.lineInStanza == y.lineInStanza
        && x.syllables == y.syllables && x.plainDeviations == y.plainDeviations
    }
  }
  let empty = BeatSuggestionCache()

  // 1. No choice, a sure passage: the suggested meter scans the passage; the reading says it's a suggestion.
  let uText = "# Ulysses\n\n" + ulysses.joined(separator: "\n") + "\n"
  let uDoc = BeatDocument(uText)
  let u = uDoc.reading(selection: at(uText, "hearth"), choices: [:], scanner: sc, cache: empty)
  check(u.choice == nil && u.suggestion?.sure == true && u.suggestion?.call.label == "iambic:5" && u.shownChoice == iam5 && u.detected,
        "no choice, blank verse: Marginalia suggests iambic 5 and the passage is shown in it (\(u.suggestion?.call.label ?? "nil"))")
  check(u.suggestion?.opening == ulysses && u.passage?.lines == ulysses,
        "detection reads the poem's opening (its verse lines; the heading isn't one)")
  let uScans = sc.scan(u, pinned: [:])
  check(uScans.map { same($0, sc.scanPassage(ulysses, choice: iam5)) } == true,
        "the suggested meter scans exactly as the same meter chosen by the writer")
  check(uScans?.allSatisfy { $0.syllables.allSatisfy { $0.beat != nil } } == true, "under a sure suggestion every syllable has its beat set")
  check(u.suggestion?.meterName == "iambic pentameter (5 beats a line)"
        && u.suggestion?.note == "Marginalia thinks this poem is in iambic pentameter (5 beats a line). This is its suggestion, not your choice. Choose a meter above to change it.",
        "the note names the meter in plain words and says it's a suggestion: '\(u.suggestion?.note ?? "")'")
  // Nothing is stored: a folder database the reading never sees stays empty, and so do this program's preferences.
  let dbURL = tmp.appendingPathComponent("detect-checks.sqlite")
  let db = try AppDatabase(url: dbURL)
  _ = uDoc.reading(selection: at(uText, "hearth"), choices: [:], scanner: sc, cache: empty)
  check(db.beatChoiceRows(doc: "Ulysses.md").isEmpty && db.beatChoices(doc: "Ulysses.md").isEmpty,
        "a suggestion writes nothing to beat_choice (the reading API has no database to write to)")

  // Common metre suggested: the passage is cut for common metre and captioned 4 and 3 beats by stanza.
  let gText = (gilpin + [""] + gilpin).joined(separator: "\n")
  let g = BeatDocument(gText).reading(selection: at(gText, "wedded"), choices: [:], scanner: sc, cache: empty)
  check(g.suggestion?.call.label == "common" && g.shownChoice == .commonMetre && g.suggestion?.meterName == "common metre (4 beats, then 3)",
        "no choice, two common-metre stanzas: common metre suggested (\(g.suggestion?.call.label ?? "nil"))")
  let gScans = sc.scan(g, pinned: [:])
  check(gScans.map { same($0, sc.scanPassage(gilpin, choice: .commonMetre)) } == true,
        "the stanza at the cursor is scanned in common metre, lines counted within the stanza")

  // 2. No choice, free verse: plain stress, no beats, and the reason.
  let rText = "# Black Riders\n\n" + riders.joined(separator: "\n")
  let r = BeatDocument(rText).reading(selection: at(rText, "clang"), choices: [:], scanner: sc, cache: empty)
  check(r.suggestion?.sure == false && r.shownChoice == .plain && !(r.suggestion?.why.isEmpty ?? true) && r.suggestion?.meterName == nil,
        "no choice, free verse: not sure, plain stress, with the reason ('\(r.suggestion?.why ?? "")')")
  let rScans = sc.scan(r, pinned: [:])
  check(rScans?.allSatisfy { $0.syllables.allSatisfy { $0.beat == nil } } == true && rScans.map { same($0, sc.scanPassage(riders, choice: .plain)) } == true,
        "not sure: every line in plain stress, no beats")
  check(r.suggestion?.note == "Marginalia isn't sure of this poem's meter, so it shows each word's own stress, with no beats. You pick: choose a meter above to see beats.",
        "not sure: the note says so and that the writer picks")

  // 3. The writer's choice wins: detection doesn't run, and a cached call for the same opening isn't used either.
  let section = uDoc.section(for: at(uText, "hearth"))
  var primed = BeatSuggestionCache()
  primed.keep(sc.detectPassage(ulysses), for: ulysses)
  let tro4 = BeatChoice.meter(Meter(.trochaic, feet: 4))
  let w = uDoc.reading(selection: at(uText, "hearth"), choices: [section.key: tro4], scanner: sc, cache: primed)
  check(w.choice == tro4 && w.suggestion == nil && !w.detected && w.shownChoice == tro4 && w.plainEntries.isEmpty,
        "a writer's choice: no suggestion, detection not run, the passage shown in the writer's meter")
  check(sc.scan(w, pinned: [:]).map { same($0, sc.scanPassage(ulysses, choice: tro4)) } == true,
        "and scanned exactly as that choice")
  // Another poem's choice doesn't stop this one's suggestion.
  let other = uDoc.reading(selection: at(uText, "hearth"), choices: ["Something else": tro4], scanner: sc, cache: empty)
  check(other.suggestion?.sure == true && other.choice == nil, "a choice for another poem leaves this one's suggestion")

  // 4. Clearing the choice ("Choose the meter…" again) brings the suggestion back.
  var chosen = BeatChosenPoems()
  chosen.set(tro4, for: section, in: uDoc)
  let withChoice = uDoc.reading(selection: at(uText, "hearth"), choices: chosen.choices(in: uDoc), scanner: sc, cache: empty)
  chosen.set(nil, for: section, in: uDoc)
  let cleared = uDoc.reading(selection: at(uText, "hearth"), choices: chosen.choices(in: uDoc), scanner: sc, cache: empty)
  check(withChoice.suggestion == nil && withChoice.shownChoice == tro4 && chosen.isEmpty
        && cleared.choice == nil && cleared.suggestion?.call.label == "iambic:5" && cleared.shownChoice == iam5,
        "the choice cleared: the suggestion is back (iambic 5), worked out again, not remembered from before")

  // 5. The writer's marks under a suggestion: honoured exactly as under the same meter chosen.
  let s0 = sc.scanPassage(ulysses, choice: iam5)[0]
  let it = s0.syllables.indices.first { s0.words[s0.syllables[$0].word].text == "It" }!
  let pins: [Int: [Int: WriterStress]] = [0: [0: s0.writerStress(true, atSyllable: it)]]
  let pinned = sc.scan(u, pinned: pins)
  let chosenPinned = sc.scanPassage(ulysses, choice: iam5, pinned: pins)
  check(pinned.map { same($0, chosenPinned) } == true && pinned?[0].syllables[it].writerMark == true && pinned?[0].syllables[it].mark == "/",
        "a writer's mark under the suggested meter: kept, theirs, and the beats re-fit exactly as under iambic 5 chosen (\(pinned?[0].scan ?? ""))")
  let rPins: [Int: [Int: WriterStress]] = [1: [0: WriterStress(stressed: true, word: 0, part: 0, of: 1)]]
  let rPinned = sc.scan(r, pinned: rPins)
  check(rPinned.map { same($0, sc.scanPassage(riders, choice: .plain, pinned: rPins)) } == true && rPinned?[1].syllables[0].writerMark == true,
        "a writer's mark in plain stress (not sure): kept as under Plain stress chosen")

  // 6. A title line above the poem (no Markdown heading, a blank line after it) is scanned with plain stress.
  let tText = "Ulysses\n\n" + ulysses.joined(separator: "\n")
  let tDoc = BeatDocument(tText)
  let whole = NSRange(location: 0, length: (tText as NSString).length)
  let t = tDoc.reading(selection: whole, choices: [:], scanner: sc, cache: empty)
  check(t.suggestion?.call.headingLines == [0] && t.suggestion?.call.label == "iambic:5" && t.plainEntries == [0],
        "a title line: detection sets it aside and the meter is still suggested (headings \(t.suggestion?.call.headingLines ?? []), \(t.suggestion?.call.label ?? "nil"))")
  let tScans = sc.scan(t, pinned: [:])
  let ref = sc.detectAndScanPassage(["Ulysses", ""] + ulysses).scans
  check(tScans.map { same($0, ref) } == true && tScans?[0].syllables.allSatisfy { $0.beat == nil } == true
        && tScans?[2].syllables.allSatisfy { $0.beat != nil } == true,
        "the title is scanned plain, the verse in the meter: exactly detectAndScanPassage's scans")
  let tPins: [Int: [Int: WriterStress]] = [0: [0: WriterStress(stressed: false, word: 0, part: 0, of: 3)]]
  check(sc.scan(t, pinned: tPins)?[0].syllables[0].writerMark == true, "a mark on the title line is kept in its plain scan")
  let tStanza = tDoc.reading(selection: at(tText, "hearth"), choices: [:], scanner: sc, cache: empty)
  check(tStanza.plainEntries.isEmpty && tStanza.passage?.lines == ulysses, "the stanza below the title: no line of it is taken for a title")

  // 7. The cache: an edit outside the opening keeps the call; an edit inside it detects again.
  let long = (0..<9).flatMap { _ in ulysses }   // 45 verse lines in one stanza: the opening is the first 40
  let lText = "# Long\n\n" + long.joined(separator: "\n") + "\n\n# Riders\n\n" + riders.joined(separator: "\n") + "\n"
  let lDoc = BeatDocument(lText)
  let lOpening = lDoc.opening(ofPoem: lDoc.section(for: at(lText, "hearth")).key)
  check(lOpening.lines == Array(long.prefix(40)), "the opening is the poem's first 40 verse lines (\(lOpening.lines.count))")
  var cache = BeatSuggestionCache()
  let first = lDoc.reading(selection: at(lText, "hearth"), choices: [:], scanner: sc, cache: cache)
  check(first.detected && first.suggestion != nil, "first reading: detection runs")
  if let s = first.suggestion { cache.keep(s.call, for: s.opening) }
  let again = lDoc.reading(selection: at(lText, "savage"), choices: [:], scanner: sc, cache: cache)
  check(!again.detected && again.suggestion?.call.label == first.suggestion?.call.label, "the cursor moved in the same poem: no detection")
  // Line 43 (past the opening) edited.
  var lines = long
  lines[42] = "A line typed far below the opening, nothing like the rest"
  let below = "# Long\n\n" + lines.joined(separator: "\n") + "\n\n# Riders\n\n" + riders.joined(separator: "\n") + "\n"
  let belowR = BeatDocument(below).reading(selection: at(below, "hearth"), choices: [:], scanner: sc, cache: cache)
  check(!belowR.detected && belowR.suggestion?.opening == first.suggestion?.opening && belowR.suggestion?.call.label == first.suggestion?.call.label,
        "an edit past the poem's first 40 lines: the opening is the same, the call comes from the cache")
  // Another poem edited.
  let elsewhere = "# Long\n\n" + long.joined(separator: "\n") + "\n\n# Riders\n\n" + riders.joined(separator: "\n") + "\nAnd one more line.\n"
  check(!BeatDocument(elsewhere).reading(selection: at(elsewhere, "hearth"), choices: [:], scanner: sc, cache: cache).detected,
        "an edit in another poem: no detection for this one")
  // Line 3 (inside the opening) edited.
  var inside = long
  inside[2] = "Matched with an agèd wife, I mete and dole"
  let inText = "# Long\n\n" + inside.joined(separator: "\n") + "\n"
  let inR = BeatDocument(inText).reading(selection: at(inText, "hearth"), choices: [:], scanner: sc, cache: cache)
  check(inR.detected && inR.suggestion?.opening == Array(inside.prefix(40)), "an edit inside the opening: detection runs again on the new opening")
  // Cache keeps at most its capacity.
  var small = BeatSuggestionCache()
  for k in 0..<(BeatSuggestionCache.capacity + 3) { small.keep(sc.detectPassage(["line \(k)"]), for: ["line \(k)"]) }
  check(small.count <= BeatSuggestionCache.capacity, "the cache holds at most \(BeatSuggestionCache.capacity) openings (\(small.count))")

  // The opening keeps stanza breaks as "" and leaves comments out.
  let sText = "# Two\n\n" + gilpin.joined(separator: "\n") + "\n<!-- a note -->\n\n\n" + gilpin.joined(separator: "\n") + "\n"
  let sDoc = BeatDocument(sText)
  check(sDoc.opening(ofPoem: sDoc.section(for: at(sText, "wedded")).key).lines == gilpin + [""] + gilpin,
        "the opening keeps one \"\" per stanza break and leaves comments out")
  // No dictionary yet: no suggestion, nothing to scan.
  let noDict = uDoc.reading(selection: at(uText, "hearth"), choices: [:], scanner: nil, cache: empty)
  check(noDict.suggestion == nil && noDict.shownChoice == nil && !noDict.detected, "no dictionary loaded: no suggestion")
}
