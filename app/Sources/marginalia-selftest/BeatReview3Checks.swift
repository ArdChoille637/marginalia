import Foundation
import MarginaliaKit
import SQLite3

/// One check (or more) per defect the third beat view review confirmed (2026-12-04), at the MarginaliaKit level: marks
/// kept by syllable index (a click erasing another word's mark after a meter change), marks moving to another syllable
/// when a meter joins th' to the next word, copies of one line sharing marks, and same-named poems trading meter
/// choices. The panel-level fixes (the click race, the clear button, multi-syllable pieces) are driven in
/// research/probes/beat-view-app/writer-marks/.
func beatReview3Checks() throws {
  print("Beat view: third review fixes")
  let index = "/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.idx"
  if FileManager.default.fileExists(atPath: index) {
    let sc = MeterScanner(dictionary: try PronouncingDictionary(indexURL: URL(fileURLWithPath: index)))
    func first(_ s: LineScan, _ word: String, part: Int = 0) -> Int? {
      s.syllables.indices.filter { s.words[s.syllables[$0].word].text == word }.dropFirst(part).first
    }

    // Marks are kept by word and syllable, not by place in the line (finding 1, and 5 with every).
    let th = "Th' eternal summer gilds them yet"
    let i4 = sc.scan(th, meter: Meter(.iambic, feet: 4)), i5 = sc.scan(th, meter: Meter(.iambic, feet: 5))
    check(i4.syllables.contains(where: \.merged) && !i5.syllables.contains(where: \.merged) && i4.syllables.count + 1 == i5.syllables.count,
          "the test line: iambic 4 reads th'e- as one syllable, iambic 5 as two (\(i4.scan) / \(i5.scan))")
    if let sum4 = first(i4, "summer"), let sum5 = first(i5, "summer"), let nal4 = i4.syllables.lastIndex(where: { i4.words[$0.word].text == "eternal" }),
       let nal5 = i5.syllables.lastIndex(where: { i5.words[$0.word].text == "eternal" }) {
      let sumLight = i4.writerStress(false, atSyllable: sum4)
      check(sum4 == nal5 && i5.syllable(of: sumLight) == sum5 && i5.syllable(of: sumLight) != nal5,
            "R3-1: a mark on sum- set under iambic 4 stays on sum- under iambic 5, not on nal, which now has its old place")
      // A merged syllable belongs to the word after it (finding 2).
      let nalUp = i4.writerStress(true, atSyllable: nal4)
      check(i4.writerStress(true, atSyllable: 0).word == nalUp.word && i4.part(ofSyllable: 0) == 0 && nalUp.part == 2 && nalUp.of == 3,
            "R3-2: th'e- counts as the first syllable of eternal, so nal is its third (\(nalUp))")
      check(i5.syllable(of: nalUp) == nal5 && i4.syllable(of: i5.writerStress(false, atSyllable: nal5)) == nal4,
            "R3-2: a mark on nal stays on nal whether or not the meter joins th' to e- (both ways)")
      let shown = sc.scan(th, meter: Meter(.iambic, feet: 5), pinned: [0: nalUp])
      check(shown.writerMarks == [nal5] && shown.plainDeviations.first == "You marked nal (in eternal) as stressed; the dictionary reads it light.",
            "R3-2: the note names the syllable the writer marked (\(shown.plainDeviations.first ?? "none"))")
      let eUp = i5.writerStress(true, atSyllable: nal5 - 2)
      check(i4.syllable(of: eUp) == 0 && i5.syllable(of: i5.writerStress(true, atSyllable: 0)) == 0
            && i4.syllable(of: i5.writerStress(true, atSyllable: 0)) == nil,
            "R3-2: a mark on e- goes to the joined th'e- syllable; one on th' alone has no syllable when th' is joined (unused, kept)")
    } else { check(false, "R3: the test line has summer and eternal") }

    let fl = "The heaven of the flower and every power"
    let am = sc.scan(fl, meter: Meter(.iambic, feet: 5)), an = sc.scan(fl, meter: Meter(.anapestic, feet: 4))
    if let pw5 = first(am, "power"), let pw4 = first(an, "power"), let ev = first(an, "every") {
      let powerLight = am.writerStress(false, atSyllable: pw5)
      check(an.syllable(of: powerLight) == pw4 && pw4 != pw5 && an.syllable(of: powerLight) != pw5,
            "R3-5: a mark on power follows it to its new place under anapestic 4; the syllable now at its old place is every's")
      let ry = an.writerStress(true, atSyllable: ev + 2), ve = an.writerStress(true, atSyllable: ev + 1)
      check(am.syllable(of: ry) == first(am, "every", part: 1) && am.syllable(of: ve) == nil
            && am.syllable(of: an.writerStress(true, atSyllable: ev)) == first(am, "every"),
            "R3-5: every read in 2 syllables (ev'ry): a mark on its first or last syllable keeps to it; one on the middle is unused")
      let heavenVen = am.writerStress(true, atSyllable: first(am, "heaven", part: 1)!)
      check(an.syllable(of: heavenVen) == nil && an.syllable(of: am.writerStress(true, atSyllable: first(am, "heaven")!)) == first(an, "heaven"),
            "R3-5: heaven read in 1 syllable: a mark on -ven is unused, one on heav- stays")
    } else { check(false, "R3: the test line has power and every") }
  } else {
    print("  (skipped: the real pronouncing dictionary isn't mounted)")
  }

  // Copies of one line are different lines (finding 3).
  let refrain = "Do not go gentle into that good night,"
  let villanelle = "# One\n\n\(refrain)\nOld age should burn and rave at close of day;\n\nThough wise men at their end know dark is right,\n\(refrain)\n\n# Two\n\n\(refrain)\n"
  let doc = BeatDocument(villanelle)
  func passage(at s: String, occurrence n: Int) -> BeatPassage? {
    var r = NSRange(location: 0, length: 0)
    var from = 0
    for _ in 0...n { r = (villanelle as NSString).range(of: s, range: NSRange(location: from, length: (villanelle as NSString).length - from)); from = NSMaxRange(r) }
    return doc.passage(selection: NSRange(location: r.location, length: 0), commonMetre: false)
  }
  let s1 = passage(at: refrain, occurrence: 0), s2 = passage(at: refrain, occurrence: 1), s3 = passage(at: refrain, occurrence: 2)
  check(s1?.id(ofLine: 0) == BeatLineID(text: refrain, copy: 0) && s2?.id(ofLine: 1) == BeatLineID(text: refrain, copy: 1)
        && s3?.id(ofLine: 0) == BeatLineID(text: refrain, copy: 2) && s2?.id(ofLine: 0).copy == 0,
        "R3-3: each copy of a refrain is its own line: copy 0, 1 and 2, counted from the top of the document")
  check(doc.verseLineIDs.count == 5 && doc.verseLineIDs.contains(BeatLineID(text: refrain, copy: 2)),
        "R3-3: verseLineIDs lists every copy (\(doc.verseLineIDs.count))")
  let sel = doc.passage(selection: NSRange(location: 0, length: (villanelle as NSString).length), commonMetre: false)
  check(sel.map { p in p.lines.indices.filter { p.lines[$0] == refrain }.map { p.id(ofLine: $0).copy } } == [0, 1, 2],
        "R3-3: a selection over all three copies tells them apart")

  // Same-named poems keep their own meter when one is added or removed above (finding 4).
  let woods = "Whose woods these are I think I know.", shall = "Shall I compare thee to a summer's day?"
  let before = BeatDocument("# Untitled\n\n\(woods)\n\n# Untitled\n\n\(shall)\n")
  let stored = ["Untitled": AppDatabase.BeatChoiceRow(choice: "iambic 4", opening: before.opening(ofSection: "Untitled")),
                "Untitled\u{1F}2": AppDatabase.BeatChoiceRow(choice: "iambic 5", opening: before.opening(ofSection: "Untitled\u{1F}2"))]
  check(before.matchSections(stored, opening: \.opening) == stored && stored["Untitled"]?.opening == "whose woods these are i think i know",
        "R3-4: nothing moved: each poem keeps its choice")
  let added = BeatDocument("# Untitled\n\nA new poem\n\n# Untitled\n\n\(woods)\n\n# Untitled\n\n\(shall)\n")
  let a = added.matchSections(stored, opening: \.opening)
  check(a["Untitled"] == nil && a["Untitled\u{1F}2"]?.choice == "iambic 4" && a["Untitled\u{1F}3"]?.choice == "iambic 5",
        "R3-4: a new poem of the same name added on top: it has no meter; the other two keep theirs (\(a.mapValues(\.choice)))")
  let removed = BeatDocument("# Untitled\n\n\(shall)\n")
  check(removed.matchSections(stored, opening: \.opening).mapValues(\.choice) == ["Untitled": "iambic 5"],
        "R3-4: the first of the two removed: the one left keeps its own meter")
  let edited = BeatDocument("# Untitled\n\nWhose woods these are I think I knew.\n\n# Untitled\n\n\(shall)\n")
  check(edited.matchSections(stored, opening: \.opening).mapValues(\.choice) == ["Untitled": "iambic 4", "Untitled\u{1F}2": "iambic 5"],
        "R3-4: a poem whose first line was edited keeps its meter (by its place)")
  let renamed = BeatDocument("# Woods\n\n\(woods)\n\n# Untitled\n\n\(shall)\n")
  check(renamed.matchSections(stored, opening: \.opening).mapValues(\.choice) == ["Untitled": "iambic 5"],
        "R3-4: a renamed heading doesn't carry its meter over (DECISIONS 2026-12-03); the other poem keeps its own")
  let top = BeatDocument("\(woods)\n\n# Untitled\n\n\(shall)\n")
  check(top.matchSections(["": AppDatabase.BeatChoiceRow(choice: "plain"), "Gone": AppDatabase.BeatChoiceRow(choice: "common")], opening: \.opening)
          .mapValues(\.choice) == ["": "plain"],
        "R3-4: the lines above the first heading keep theirs; a heading the document no longer has is dropped")

  // The folder database: choices keep their poem's first line; old marks are carried into the new table.
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("marginalia-r3-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let url = dir.appendingPathComponent("app.sqlite")
  var raw: OpaquePointer?
  sqlite3_open(url.path, &raw)
  let old = """
    CREATE TABLE beat_choice(doc TEXT NOT NULL, section TEXT NOT NULL, choice TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, section));
    INSERT INTO beat_choice VALUES('Poems.md', 'Untitled', 'iambic 4', 1);
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, syllable INTEGER NOT NULL, mark TEXT NOT NULL, word INTEGER, part INTEGER, ts REAL NOT NULL, PRIMARY KEY(doc, line, syllable));
    INSERT INTO stress_mark VALUES('Poems.md', 'Shall I compare thee to a summer''s day?', 2, '/', 2, 0, 1);
    INSERT INTO stress_mark VALUES('Poems.md', 'Shall I compare thee to a summer''s day?', 5, 'x', NULL, NULL, 2);
    """
  check(sqlite3_exec(raw, old, nil, nil, nil) == SQLITE_OK, "R3: an old folder database made for the migration check")
  sqlite3_close(raw)
  let db = try AppDatabase(url: url)
  check(db.stressMarks(doc: "Poems.md") == [BeatLineID(text: shall): [WriterStress(stressed: true, word: 2, part: 0)]],
        "R3: marks in the old table move to the new one as the line's first copy, by word and part (one kept only by place is dropped)")
  check(db.beatChoiceRows(doc: "Poems.md") == ["Untitled": AppDatabase.BeatChoiceRow(choice: "iambic 4", opening: "")],
        "R3: an old meter choice is kept, with no first line yet")
  db.setBeatChoices(a.mapValues { $0 }, doc: "Poems.md")
  check(db.beatChoiceRows(doc: "Poems.md") == a && db.beatChoices(doc: "Poems.md") == ["Untitled\u{1F}2": "iambic 4", "Untitled\u{1F}3": "iambic 5"],
        "R3-4: choices stored again under their poems' keys now, each with its first line")
  let again = try AppDatabase(url: url)
  check(again.beatChoiceRows(doc: "Poems.md") == a, "R3: opening the database again changes nothing")
}
