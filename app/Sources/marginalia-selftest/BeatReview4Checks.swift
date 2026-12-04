import Foundation
import MarginaliaKit
import SQLite3

/// One check (or more) per defect the fourth beat view review confirmed (2026-12-04), at the MarginaliaKit level:
/// copies of a refrain kept by their neighbours, not by their count from the top (A); meter choices kept up to date with
/// their poems' first lines while the writer types (B); the stress_mark table made again rather than migrated, in one
/// transaction (C+E); and the footer's note on hidden marks (D). The panel-level side (the model keeping marks and
/// choices up to date while typing, and when the note shows) is driven in research/probes/beat-view-app/writer-marks/.
func beatReview4Checks() throws {
  print("Beat view: fourth review fixes")

  // A. Which stored mark each verse line shows, as the panel does it: the stored lines matched to the lines now.
  func shows(_ text: String, _ stored: [BeatLineAnchor: String]) -> [String] {
    let doc = BeatDocument(text), m = doc.matchLines(stored.keys)
    return doc.verseLineAnchors.map { a in m[a.id].flatMap { stored[$0.stored] } ?? "-" }
  }
  /// The panel's keeping up while the writer types: a stored line found without doubt takes the line's neighbours now.
  func keptUp(_ text: String, _ stored: [BeatLineAnchor: String]) -> [BeatLineAnchor: String] {
    var out = stored
    for m in BeatDocument(text).matchLines(stored.keys).values where m.clear && m.now != m.stored && out[m.now] == nil {
      out[m.now] = out.removeValue(forKey: m.stored)
    }
    return out
  }
  func anchors(_ text: String) -> [BeatLineAnchor] { BeatDocument(text).verseLineAnchors }

  let R = "Do not go gentle into that good night,"
  let old = "Old age should burn and rave at close of day;", wise = "Though wise men at their end know dark is right,"
  let base = "\(R)\n\(old)\n\n\(wise)\n\(R)\n"
  let a0 = anchors(base)
  check(a0.map(\.copy) == [0, 0, 0, 1] && a0[0] == BeatLineAnchor(text: R, above: "", below: old, copy: 0)
        && a0[3] == BeatLineAnchor(text: R, above: wise, below: "", copy: 1),
        "R4-A: each verse line is stored with its text, its nearest verse lines above and below (across the blank line) and its copy")
  let marked = [a0[0]: "A", a0[3]: "B"]
  check(shows(base, marked) == ["A", "-", "-", "B"], "R4-A: nothing changed: each copy shows its own mark")
  let addedAbove = "\(R)\nA new line of verse is here;\n\n" + base
  check(shows(addedAbove, marked) == ["-", "-", "A", "-", "-", "B"],
        "R4-A (a): a stanza starting with the refrain added above: the new copy has no mark; both old copies keep their own (\(shows(addedAbove, marked)))")
  let firstGone = "\(wise)\n\(R)\n"
  check(shows(firstGone, marked) == ["-", "B"], "R4-A (b): the first stanza deleted: the copy left keeps its own mark, B (\(shows(firstGone, marked)))")
  check(!BeatDocument(firstGone).matchLines(marked.keys).values.contains { $0.stored == a0[0] },
        "R4-A (b): the deleted copy's mark finds no line, so it is forgotten")
  let topEdited = base.replacingOccurrences(of: "\(R)\n\(old)", with: "Do not go gently into that good night,\n\(old)")
  check(shows(topEdited, marked) == ["-", "-", "-", "B"],
        "R4-A (c): the top copy edited: it loses its mark, and the untouched bottom copy keeps its own, B (\(shows(topEdited, marked)))")
  check(!BeatDocument(topEdited).matchLines(marked.keys).values.contains { $0.stored == a0[0] },
        "R4-A (c): the edited line's mark goes nowhere else")
  let both = "\(R)\n\(old)\n\n\(wise)\n\(R)\n"
  check(shows(both, [a0[3]: "B"]) == ["-", "-", "-", "B"] && shows(both, [a0[0]: "A"]) == ["A", "-", "-", "-"],
        "R4-A: a mark on one copy never shows on the other")

  // Two identical lines next to each other.
  let x = "The woods are lovely, dark and deep,", y = "And miles to go before I sleep,", z = "Whose woods these are I think I know."
  let pair = "\(x)\n\(R)\n\(R)\n\(y)\n"
  let ap = anchors(pair)
  let pairMarks = [ap[1]: "1", ap[2]: "2"]
  check(shows(pair, pairMarks) == ["-", "1", "2", "-"], "R4-A: two identical lines side by side keep their own marks")
  check(shows(pair.replacingOccurrences(of: x, with: z), pairMarks) == ["-", "1", "2", "-"]
        && shows(pair.replacingOccurrences(of: y, with: z), pairMarks) == ["-", "1", "2", "-"],
        "R4-A: side by side, with the line above or below them edited: still their own")
  check(shows("\(R)\n\(z)\n\n" + pair, pairMarks) == ["-", "-", "-", "1", "2", "-"],
        "R4-A: side by side, with a stanza starting with the same line added above: the new copy has none")

  // A refrain whose neighbour is edited too.
  let rage = old.replacingOccurrences(of: "rave", with: "rage")
  let neighbourEdited = base.replacingOccurrences(of: old, with: rage)
  check(shows(neighbourEdited, marked) == ["A", "-", "-", "B"],
        "R4-A: the line under the top copy edited: both copies keep their own marks")
  let m1 = BeatDocument(neighbourEdited).matchLines(marked.keys)
  check(m1[BeatLineID(text: R, copy: 0)]?.clear == true && m1[BeatLineID(text: R, copy: 0)]?.now.below == rage,
        "R4-A: that match is certain (no other copy left), so its neighbours are brought up to date")
  let updated = keptUp(neighbourEdited, marked)
  check(updated.keys.contains(BeatLineAnchor(text: R, above: "", below: rage, copy: 0)) && updated.count == 2,
        "R4-A: kept up to date while typing: the top copy's mark is now stored with the edited line below it")
  let thenAdded = "\(R)\nA new line of verse is here;\n\n" + neighbourEdited
  check(shows(thenAdded, updated) == ["-", "-", "A", "-", "-", "B"],
        "R4-A: then a stanza starting with the refrain added above: still each its own (\(shows(thenAdded, updated)))")
  check(shows(thenAdded, marked) == ["A", "-", "-", "-", "-", "B"],
        "R4-A: (without keeping up, the top copy's mark would have had nothing to go by and gone to the first copy)")
  let editedAndChanged = neighbourEdited.replacingOccurrences(of: "\(R)\n\(rage)", with: "Do not go gently into that good night,\n\(rage)")
  check(shows(editedAndChanged, updated) == ["-", "-", "-", "B"],
        "R4-A: the refrain itself then edited: it loses its mark; the other copy keeps its own")

  // The copy number settles a tie only.
  let twice = "\(x)\n\(R)\n\(y)\n\n\(x)\n\(R)\n\(y)\n"
  let at = anchors(twice)
  check(at[1].above == at[4].above && at[1].below == at[4].below
        && shows(twice, [at[1]: "1", at[4]: "2"]) == ["-", "1", "-", "-", "2", "-"],
        "R4-A: two copies with the same neighbours: told apart by their copy number")
  let m2 = BeatDocument(twice).matchLines([at[1]])
  check(m2[at[1].id]?.clear == false, "R4-A: and that match is not certain, so it isn't brought up to date")

  // A passage gives each line's stored form; a selection over a stanza break keeps the true neighbours.
  let villanelle = "# One\n\n\(base)"
  let doc = BeatDocument(villanelle)
  let ns = villanelle as NSString
  let bottom = doc.passage(selection: NSRange(location: ns.range(of: wise).location, length: 0), commonMetre: false)
  let all = doc.passage(selection: NSRange(location: 0, length: ns.length), commonMetre: false)
  check(bottom?.anchor(ofLine: 1) == BeatLineAnchor(text: R, above: wise, below: "", copy: 1)
        && bottom?.anchor(ofLine: 0) == BeatLineAnchor(text: wise, above: old, below: R, copy: 0),
        "R4-A: a stanza's lines carry their neighbours across the blank line (what a new mark is stored with)")
  check(all.map { p in p.lines.indices.filter { !p.lines[$0].isEmpty }.map { p.anchor(ofLine: $0) } } == doc.verseLineAnchors,
        "R4-A: a selection over the whole poem gives the same stored forms")

  // B. Meter choices kept up to date with their poems' first lines while the writer types.
  struct C: Equatable { let choice: String; let opening: String }
  func keep(_ d: BeatDocument, _ s: [String: C], _ l: BeatSectionLayout?) -> [String: C]? {
    d.keptCurrent(s, opening: \.opening, since: l, reopened: { C(choice: $0.choice, opening: $1) })
  }
  let d1 = BeatDocument("# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n")
  let stored = ["Untitled\u{1F}2": C(choice: "anapestic 4", opening: d1.opening(ofSection: "Untitled\u{1F}2"))]
  let d2 = BeatDocument("# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here, revised\n")
  let k2 = keep(d2, stored, d1.sectionLayout)
  check(k2 == ["Untitled\u{1F}2": C(choice: "anapestic 4", opening: "beta line here revised")],
        "R4-B: the second poem's first line revised: its choice now keeps the revised line (\(k2?["Untitled\u{1F}2"]?.opening ?? "none"))")
  let d3 = BeatDocument("# Untitled\n\nAlpha line here\n\n# Untitled\n\nGamma line here\n\n# Untitled\n\nBeta line here, revised\n")
  check(k2.map { d3.matchSections($0, opening: \.opening) } == ["Untitled\u{1F}3": C(choice: "anapestic 4", opening: "beta line here revised")],
        "R4-B: then a third Untitled added between them: the choice stays on the revised poem; the new one has none")
  check(d3.matchSections(stored, opening: \.opening).keys.sorted() == ["Untitled\u{1F}2"],
        "R4-B: (without keeping it up to date, the choice would have gone to the new poem: the defect)")
  check(keep(d3, stored, d1.sectionLayout) == nil,
        "R4-B: both changes at once (first line revised and a poem added): not certain, so nothing is stored")
  check(keep(d2, stored, nil) == nil && keep(d1, stored, nil) == stored,
        "R4-B: with nothing to compare against, a match by place is never certain; a match by first line is")
  check(keep(d1, stored, d1.sectionLayout) == stored, "R4-B: nothing changed: the same choices (nothing to store)")
  let typingHeading = BeatDocument("# Untitled\n\nAlpha line here\n\n# Untitle\n\nBeta line here\n")
  check(keep(typingHeading, stored, d1.sectionLayout) == nil,
        "R4-B: a heading being retyped (the choice has no poem for a moment): left as it is, not forgotten")
  let sameFirst = BeatDocument("# Untitled\n\nBeta line here\n\n# Untitled\n\nBeta line here\n")
  check(keep(sameFirst, stored, d1.sectionLayout) == nil, "R4-B: two poems of the name with the same first line: not certain")
  let alsoTop = ["": C(choice: "plain", opening: ""), "Untitled\u{1F}2": stored["Untitled\u{1F}2"]!]
  let d4 = BeatDocument("A line above the headings\n\n# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n")
  check(keep(d4, alsoTop, d4.sectionLayout) == ["": C(choice: "plain", opening: "a line above the headings"),
                                                "Untitled\u{1F}2": stored["Untitled\u{1F}2"]!],
        "R4-B: the lines above the first heading keep their choice and their first line too")

  // D. The footer's note on marks this reading leaves out.
  let iamb = BeatChoice.meter(Meter(.iambic, feet: 5))
  check(iamb.hiddenMarksNote(kept: 2, shown: 2) == nil && iamb.hiddenMarksNote(kept: 0, shown: 0) == nil,
        "R4-D: no note when every mark shows, or there are none")
  check(iamb.hiddenMarksNote(kept: 3, shown: 2)?.hasPrefix("One of your marks on these lines is on a syllable this meter leaves out") == true
        && iamb.hiddenMarksNote(kept: 4, shown: 2)?.hasPrefix("Some of your marks on these lines are on syllables this meter leaves out") == true,
        "R4-D: some hidden: \"One of\" or \"Some of\"")
  check(iamb.hiddenMarksNote(kept: 2, shown: 0)?.hasPrefix("All your marks on these lines are on syllables") == true
        && iamb.hiddenMarksNote(kept: 1, shown: 0)?.hasPrefix("Your mark on these lines is on a syllable") == true,
        "R4-D: all hidden: says all, never \"some\" (\(iamb.hiddenMarksNote(kept: 2, shown: 0) ?? ""))")
  let plainNote = BeatChoice.plain.hiddenMarksNote(kept: 2, shown: 1) ?? ""
  check(plainNote.contains("plain stress") && !plainNote.lowercased().contains("meter"),
        "R4-D: under plain stress the note doesn't mention a meter (\(plainNote))")

  // C+E. The stress_mark table: made again (in one transaction), never migrated.
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("marginalia-r4-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  func raw(_ url: URL, _ sql: String) -> Bool {
    var h: OpaquePointer?
    guard sqlite3_open(url.path, &h) == SQLITE_OK else { return false }
    defer { sqlite3_close(h) }
    return sqlite3_exec(h, sql, nil, nil, nil) == SQLITE_OK
  }
  func columns(_ url: URL, _ table: String) -> [String] {
    var h: OpaquePointer?, st: OpaquePointer?, out: [String] = []
    guard sqlite3_open(url.path, &h) == SQLITE_OK else { return [] }
    defer { sqlite3_close(h) }
    guard sqlite3_prepare_v2(h, "PRAGMA table_info(\(table))", -1, &st, nil) == SQLITE_OK else { return [] }
    while sqlite3_step(st) == SQLITE_ROW { out.append(String(cString: sqlite3_column_text(st, 1))) }
    sqlite3_finalize(st)
    return out
  }
  let shapeA = dir.appendingPathComponent("a.sqlite"), shapeB = dir.appendingPathComponent("b.sqlite"), bad = dir.appendingPathComponent("c.sqlite")
  check(raw(shapeA, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, syllable INTEGER NOT NULL, mark TEXT NOT NULL, word INTEGER, part INTEGER, ts REAL NOT NULL, PRIMARY KEY(doc, line, syllable));
    INSERT INTO stress_mark VALUES('p.md', 'Th'' eternal summer gilds them yet', 1, '/', 1, 0, 1);
    """) && raw(shapeB, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, copy INTEGER NOT NULL, word INTEGER NOT NULL, part INTEGER NOT NULL, syllables INTEGER NOT NULL, mark TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, line, copy, word, part, syllables));
    INSERT INTO stress_mark VALUES('p.md', 'Th'' eternal summer gilds them yet', 0, 1, 0, 3, '/', 1);
    CREATE TABLE beat_choice(doc TEXT NOT NULL, section TEXT NOT NULL, choice TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, section));
    INSERT INTO beat_choice VALUES('p.md', '', 'iambic 4', 1);
    """), "R4-C: test databases with the two older stress_mark shapes (by syllable; by copy without neighbours)")
  let want = ["doc", "line", "above", "below", "copy", "word", "part", "syllables", "mark", "ts"]
  let dbA = try AppDatabase(url: shapeA), dbB = try AppDatabase(url: shapeB)
  check(dbA.stressMarks(doc: "p.md").isEmpty && dbB.stressMarks(doc: "p.md").isEmpty
        && columns(shapeA, "stress_mark") == want && columns(shapeB, "stress_mark") == want,
        "R4-C: either older table is dropped and made again in the current shape; no old mark is carried over (so none lands on the wrong syllable)")
  check(dbB.beatChoiceRows(doc: "p.md") == ["": AppDatabase.BeatChoiceRow(choice: "iambic 4", opening: "")],
        "R4-C: meter choices are kept (their table only gains the first-line column)")
  let line = BeatLineAnchor(text: "Th' eternal summer gilds them yet", above: "", below: "", copy: 0)
  dbB.setStressMarks([WriterStress(stressed: true, word: 1, part: 1, of: 3)], doc: "p.md", line: line)
  let again = try AppDatabase(url: shapeB)
  check(again.stressMarks(doc: "p.md") == [line: [WriterStress(stressed: true, word: 1, part: 1, of: 3)]],
        "R4-C: opening a current database again keeps its marks (nothing is dropped twice)")
  // One transaction: an error partway leaves the database as it was. (An index named beat_file makes the CREATE fail
  // after the old table has been dropped.)
  check(raw(bad, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, syllable INTEGER NOT NULL, mark TEXT NOT NULL, word INTEGER, part INTEGER, ts REAL NOT NULL, PRIMARY KEY(doc, line, syllable));
    INSERT INTO stress_mark VALUES('p.md', 'a line', 1, '/', 1, 0, 1);
    CREATE TABLE other(x); CREATE INDEX beat_file ON other(x);
    """), "R4-E: a database whose setup will fail partway")
  var failed = false
  do { _ = try AppDatabase(url: bad) } catch { failed = true }
  check(failed && columns(bad, "stress_mark").contains("syllable") && columns(bad, "thesis").isEmpty,
        "R4-E: the setup fails and is rolled back as a whole: the old table is still there, no new table was made")

  // Changes kept up to date while typing are written only over what was last read.
  let db = try AppDatabase(url: dir.appendingPathComponent("d.sqlite"))
  let l0 = BeatLineAnchor(text: R, above: "", below: old, copy: 0), l1 = BeatLineAnchor(text: R, above: "", below: rage, copy: 0)
  let mk = [WriterStress(stressed: true, word: 0, part: 0, of: 1)]
  db.setStressMarks(mk, doc: "v.md", line: l0)
  let before = db.stressMarks(doc: "v.md")
  check(db.replaceStressMarks([l1: mk], doc: "v.md", ifStill: before) && db.stressMarks(doc: "v.md") == [l1: mk],
        "R4-A: marks stored again with their line's neighbours now (in one go)")
  check(!db.replaceStressMarks([l0: mk], doc: "v.md", ifStill: before) && db.stressMarks(doc: "v.md") == [l1: mk],
        "R4-A: not written when the database no longer holds what was last read")
  db.renameDoc(from: "v.md", to: "w.md")
  check(!db.replaceStressMarks([l0: mk], doc: "v.md", ifStill: [l1: mk]) && db.stressMarks(doc: "v.md").isEmpty,
        "R4-A: never written under a path the file has left (renamed)")
  let mk2 = mk + [WriterStress(stressed: false, word: 1, part: 0, of: 1)]
  db.moveStressMarks(mk2, doc: "w.md", from: l1, to: l0)
  check(db.stressMarks(doc: "w.md") == [l0: mk2], "R4-A: marking a line again stores its marks with its neighbours now, the old ones gone")
  let rows = ["Untitled\u{1F}2": AppDatabase.BeatChoiceRow(choice: "anapestic 4", opening: "beta line here")]
  db.setBeatChoices(rows, doc: "w.md")
  let revised = ["Untitled\u{1F}2": AppDatabase.BeatChoiceRow(choice: "anapestic 4", opening: "beta line here revised")]
  check(db.replaceBeatChoices(revised, doc: "w.md", ifStill: rows) && db.beatChoiceRows(doc: "w.md") == revised
        && !db.replaceBeatChoices(rows, doc: "w.md", ifStill: rows) && db.beatChoiceRows(doc: "w.md") == revised,
        "R4-B: a choice's first line stored again only over what was last read")

  // Speed: the line matching runs on every refresh.
  var big: [String] = [], stanzas = 0
  while big.count < 2000 {
    for k in 0..<3 { big.append("Line \(stanzas) \(k) of a long poem with several words in it,") }
    big.append(stanzas % 2 == 0 ? R : "Rage, rage against the dying of the light.")
    big.append("")
    stanzas += 1
  }
  let bigText = big.joined(separator: "\n")
  let bigLines = anchors(bigText)
  let refrains = bigLines.filter { $0.text == R || $0.text.hasPrefix("Rage") }
  let others = bigLines.filter { !($0.text == R || $0.text.hasPrefix("Rage")) }
  let stored200 = Array(refrains.prefix(100)) + Array(others.prefix(100))
  let edited = "\(R)\nA new stanza on top,\n\n" + bigText
  // As the model opens a document: the marks read from the database, the document read, the two matched.
  for (k, a) in stored200.enumerated() { db.setStressMarks([WriterStress(stressed: k % 2 == 0, word: 0, part: 0, of: 1)], doc: "big.md", line: a) }
  var times: [Double] = [], matched = 0
  for _ in 0..<7 {
    let t0 = Date()
    let m = BeatDocument(edited).matchLines(db.stressMarks(doc: "big.md").keys)
    times.append(Date().timeIntervalSince(t0) * 1000); matched = m.count
  }
  times.sort()
  check(bigLines.count >= 1600 && matched == 200 && times[3] < 50,
        "R4-A: a \(big.count)-line document with 200 marks (100 on refrain copies), a stanza added on top: marks read, document read and matched in \(String(format: "%.1f", times[3])) ms (middle of 7; fastest \(String(format: "%.1f", times[0])), slowest \(String(format: "%.1f", times[6]))), under 50")
  let shifted = shows(edited, Dictionary(uniqueKeysWithValues: stored200.enumerated().map { ($0.element, "\($0.offset)") }))
  let expected = ["-", "-"] + shows(bigText, Dictionary(uniqueKeysWithValues: stored200.enumerated().map { ($0.element, "\($0.offset)") }))
  check(shifted == expected, "R4-A: on that document every mark stays on its own line, refrain copies included")
}
