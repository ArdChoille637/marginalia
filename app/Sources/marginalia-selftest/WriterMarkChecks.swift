import Foundation
import MarginaliaKit

/// The writer's own stress marks (DECISIONS 2026-12-04, "This line only"): the scanner keeps them and fits the beats
/// around them, never reports them as the dictionary's, and scans exactly as before without them; the folder's database
/// keeps them per document and line (its text and which copy of it), each by its word and the syllable in it.
func writerMarkChecks() throws {
  print("Writer's stress marks: scanner")
  let fixture = """
  a AH0; a(2) EY1; and AH0 N D; and(2) AE1 N D; are AA1 R; are(2) ER0; compare K AH0 M P EH1 R; dark D AA1 R K
  day D EY1; deep D IY1 P; garden G AA1 R D AH0 N; heaven HH EH1 V AH0 N; i AY1; is IH1 Z; lovely L AH1 V L IY0
  place P L EY1 S; shall SH AE1 L; summer's S AH1 M ER0 Z; the DH AH0; the(2) DH AH1; the(3) DH IY0; thee DH IY1
  to T UW1; to(2) T IH0; to(3) T AH0; walked W AO1 K T; woods W UH1 D Z; in IH0 N; we W IY1
  """.replacingOccurrences(of: "; ", with: "\n")
  let sc = MeterScanner(dictionary: try PronouncingDictionary(dictText: fixture))
  let iam5 = Meter(.iambic, feet: 5)
  let shall = "Shall I compare thee to a summer's day?"
  func same(_ a: LineScan, _ b: LineScan) -> Bool {
    a.scan == b.scan && a.deviations == b.deviations && a.syllables == b.syllables && a.cost == b.cost
      && a.feet == b.feet && a.meter == b.meter && a.words == b.words && a.deviationDetails == b.deviationDetails
  }

  // No marks: exactly the scan without them, on every path.
  let plain = sc.scan(shall, meter: iam5)
  check(same(sc.scan(shall, meter: iam5, pinned: [:]), plain) && same(sc.plainBeats(shall, pinned: [:]), sc.plainBeats(shall)),
        "no marks: scan(_:meter:pinned:) and plainBeats(_:pinned:) give exactly the scan without them")
  let lines = [shall, "", "The woods are lovely, dark and deep", "And heaven is the place"]
  for choice in [BeatChoice.meter(iam5), .commonMetre, .plain] {
    let a = sc.scanPassage(lines, choice: choice), b = sc.scanPassage(lines, choice: choice, pinned: [:])
    check(a.count == b.count && zip(a, b).allSatisfy { same($0, $1) && $0.stanzaBreak == $1.stanzaBreak && $0.lineInStanza == $1.lineInStanza },
          "no marks: scanPassage(_:choice:pinned:) is scanPassage(_:choice:) exactly (\(choice))")
  }
  check(plain.writerMarks.isEmpty && !plain.words.contains(where: \.writerMarked)
        && !plain.deviationDetails.contains { $0.kind == .writerMark },
        "no marks: no syllable, word or note is the writer's")

  // A mark is kept as given, said to be the writer's, and never passed off as the dictionary's.
  let up = sc.scan(shall, meter: iam5, pinned: [0: WriterStress(stressed: true)])
  check(up.syllables[0].mark == "/" && up.syllables[0].writerMark && up.syllables[0].kind == .weakMonosyllable
        && up.words[0].writerMarked && up.words[0].marks == "/" && up.writerMarks == [0]
        && !up.words.dropFirst().contains(where: \.writerMarked),
        "a stressed mark on Shall: shown /, the writer's, its dictionary class still a light word (\(up.scan))")
  check(up.plainDeviations.first == "You marked Shall as stressed; the dictionary reads it light."
        && up.deviationDetails.first?.kind == .writerMark && up.deviationDetails.first?.syllables == [0],
        "its note comes first, in plain words: 'You marked Shall as stressed; the dictionary reads it light.' (\(up.plainDeviations))")
  check(up.syllables[0].deviations.contains { $0.hasPrefix("writer's mark: syllable 1") },
        "the syllable lists the writer's-mark label among its deviations (\(up.syllables[0].deviations))")

  // The beats are fitted again around the marks: com- stressed, -pare light moves them.
  let com = sc.scan(shall, meter: iam5, pinned: [2: WriterStress(stressed: true), 3: WriterStress(stressed: false)])
  check(com.syllables[2].mark == "/" && com.syllables[3].mark == "x" && com.syllables[2].beat == true
        && com.syllables[3].beat == false && plain.syllables[2].beat == false && plain.syllables[3].beat == true,
        "the beats re-fit: with com- marked stressed and -pare light, com- takes the beat -pare had (\(plain.scan) → \(com.scan))")
  check(com.plainDeviations.contains("You marked com (in compare) as stressed; the dictionary reads it light.")
        && com.plainDeviations.contains("You marked pare (in compare) as light; the dictionary reads it stressed."),
        "a mark on part of a word names the part and the word (\(com.plainDeviations.prefix(2)))")
  check(com.syllables.count == plain.syllables.count && com.words.map(\.reading) == plain.words.map(\.reading),
        "marks change no word's reading, so no syllable index moves")

  // A light mark is never promoted; a stressed one never demoted.
  let to = sc.scan(shall, meter: iam5, pinned: [5: WriterStress(stressed: false)])
  check(plain.deviations.contains("promoted: to") && to.syllables[5].mark == "x" && !to.deviations.contains("promoted: to"),
        "a light mark on to: not promoted, though the dictionary's reading would be (\(to.scan))")
  let woods = "The woods are lovely, dark and deep"
  let darkPlain = sc.scan(woods, meter: Meter(.iambic, feet: 4))
  if let di = darkPlain.syllables.indices.first(where: { darkPlain.words[darkPlain.syllables[$0].word].text == "lovely" }) {
    let pinned = sc.scan(woods, meter: Meter(.iambic, feet: 4), pinned: [di + 1: WriterStress(stressed: true)])
    check(pinned.syllables[di + 1].mark == "/" && pinned.syllables[di + 1].writerMark
          && !pinned.deviationDetails.contains { $0.kind == .demotion && $0.syllables.contains(di + 1) },
          "a stressed mark is kept /, never demoted (\(pinned.scan))")
  }

  // Plain stress (free verse): marks shown, no beats.
  let free = sc.plainBeats(woods, pinned: [0: WriterStress(stressed: true)])
  check(free.syllables[0].mark == "/" && free.syllables[0].writerMark && free.meter == nil && free.syllables.allSatisfy { $0.beat == nil }
        && free.plainDeviations.first == "You marked The as stressed; the dictionary reads it light.",
        "plain stress: the writer's mark shown, no beats (\(free.scan))")
  let viaPassage = sc.scanPassage([woods], choice: .plain, pinned: [0: [0: WriterStress(stressed: true)]])
  check(same(viaPassage[0], free), "scanPassage(.plain, pinned:) gives what plainBeats(_:pinned:) gives")

  // A word the dictionary doesn't have: the writer's mark replaces ?.
  let zorb = "We walked in zorbish garden"
  let zp = sc.plainBeats(zorb)
  if let zi = zp.syllables.indices.first(where: { zp.syllables[$0].mark == "?" }) {
    let zs = zp.syllables.indices.filter { zp.syllables[$0].word == zp.syllables[zi].word }
    var all: [Int: WriterStress] = [:]
    for (k, i) in zs.enumerated() { all[i] = WriterStress(stressed: k == 0) }
    let zm = sc.plainBeats(zorb, pinned: all)
    check(zs.allSatisfy { zm.syllables[$0].mark != "?" && zm.syllables[$0].writerMark && zm.syllables[$0].kind == .unknown }
          && zm.words[zp.syllables[zi].word].unknown
          && zm.plainDeviations.contains("zorbish isn't in the pronouncing dictionary; the stress shown is your mark.")
          && zm.plainDeviations.contains { $0.hasPrefix("You marked") && $0.hasSuffix("the dictionary doesn't have this word.") },
          "an unknown word the writer marked: their marks instead of ?, still not in the dictionary, and said so (\(zm.scan); \(zm.plainDeviations))")
  } else { check(false, "zorbish is unknown in the fixture") }

  // Placing marks: by word and part when given (an index that moved still finds its syllable); out of range: unused.
  let gi = plain.syllables.indices.first { plain.words[plain.syllables[$0].word].text == "compare" }!
  let byWord = sc.scan(shall, meter: iam5, pinned: [0: WriterStress(stressed: true, word: plain.syllables[gi].word, part: 1)])
  check(byWord.writerMarks == [gi + 1] && byWord.syllables[gi + 1].mark == "/" && !byWord.syllables[0].writerMark,
        "a mark with a word and part goes on that syllable of that word, whatever index it was kept under")
  let missing = sc.scan(shall, meter: iam5, pinned: [0: WriterStress(stressed: true, word: 0, part: 3), 99: WriterStress(stressed: false)])
  check(same(missing, plain), "a mark on a syllable the line doesn't have (word too short, index past the end) is unused")
  check(plain.part(ofSyllable: gi) == 0 && plain.part(ofSyllable: gi + 1) == 1, "part(ofSyllable:) counts within the word")

  // A passage: each line's marks by its place in the passage; other lines as without.
  let pass = sc.scanPassage(lines, choice: .meter(iam5), pinned: [0: [2: WriterStress(stressed: true), 3: WriterStress(stressed: false)]])
  let base = sc.scanPassage(lines, choice: .meter(iam5))
  check(same(pass[0], com) && same(pass[2], base[2]) && same(pass[3], base[3]) && pass[1].stanzaBreak,
        "scanPassage(pinned:): marks go to their own line only")
  check(WriterStress(mark: "/")?.stressed == true && WriterStress(mark: "x")?.stressed == false && WriterStress(mark: "?") == nil
        && WriterStress(stressed: true).mark == "/", "WriterStress reads and gives / and x only")

  print("Writer's stress marks: storage")
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("marginalia-marks-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  let db = try AppDatabase(url: dir.appendingPathComponent("app.sqlite"))
  let shallID = BeatLineAnchor(text: shall), woodsID = BeatLineAnchor(text: woods)
  let comMark = plain.writerStress(true, atSyllable: gi), pareMark = plain.writerStress(false, atSyllable: gi + 1)
  check(comMark == WriterStress(stressed: true, word: plain.syllables[gi].word, part: 0, of: 2)
        && pareMark == WriterStress(stressed: false, word: plain.syllables[gi].word, part: 1, of: 2),
        "writerStress(_:atSyllable:) names the word, the syllable in it and the word's syllable count")
  db.setStressMarks([comMark, pareMark], doc: "Poems.md", line: shallID)
  db.setStressMarks([WriterStress(stressed: true, word: 0, part: 0, of: 1)], doc: "Poems.md", line: woodsID)
  db.setStressMarks([WriterStress(stressed: true, word: 0, part: 0, of: 1)], doc: "Other.md", line: shallID)
  let kept = db.stressMarks(doc: "Poems.md")
  check(kept[shallID] == [comMark, pareMark] && kept[woodsID] == [WriterStress(stressed: true, word: 0, part: 0, of: 1)]
        && db.stressMarks(doc: "Other.md").count == 1,
        "marks are kept per document and stored line (text, neighbours, copy), by word and part, in the order set")
  check(same(sc.scanPassage([shall], choice: .meter(iam5), pinned: [0: [0: comMark, 1: pareMark]])[0], com),
        "stored marks scan as the marks given by index")
  db.setStressMarks([pareMark], doc: "Poems.md", line: shallID)
  check(db.stressMarks(doc: "Poems.md")[shallID] == [pareMark], "setting a line's marks keeps exactly those")
  db.setStressMarks([], doc: "Poems.md", line: shallID)
  check(db.stressMarks(doc: "Poems.md")[shallID] == nil, "no marks: the line has no entry")
  db.setStressMarks([comMark], doc: "Poems.md", line: BeatLineAnchor(text: shall, copy: 1))
  check(db.stressMarks(doc: "Poems.md")[shallID] == nil && db.stressMarks(doc: "Poems.md")[BeatLineAnchor(text: shall, copy: 1)] == [comMark],
        "the second copy of a line keeps its own marks; the first has none")
  check(db.stressMarks(doc: "Poems.md")[BeatLineAnchor(text: "Shall I compare thee to a summer's day")] == nil,
        "a line whose text changed (even by one character) has no marks")
  db.pruneStressMarks(doc: "Poems.md", keep: [woodsID, shallID])
  check(db.stressMarks(doc: "Poems.md").keys.sorted { $0.text < $1.text } == [woodsID],
        "pruning forgets marks on lines the document no longer has (here, a second copy that's gone)")
  db.setStressMarks([comMark], doc: "Poems.md", line: shallID)
  db.setStressMarks([comMark], doc: "Poems.md", line: BeatLineAnchor(text: shall, copy: 1))
  db.clearStressMarks(doc: "Poems.md", lines: [shallID])
  check(Set(db.stressMarks(doc: "Poems.md").keys) == [woodsID, BeatLineAnchor(text: shall, copy: 1)],
        "clearing the shown lines forgets only their marks, not another copy's")
  db.clearStressMarks(doc: "Poems.md", lines: [BeatLineAnchor(text: shall, copy: 1)])
  db.renameDoc(from: "Poems.md", to: "Collected.md")
  check(db.stressMarks(doc: "Poems.md").isEmpty && db.stressMarks(doc: "Collected.md")[woodsID] != nil,
        "a renamed document keeps its marks; nothing is left at the old path")
  db.clearBeatChoices(doc: "Other.md")
  check(db.stressMarks(doc: "Other.md").isEmpty, "a new file at a path (clearBeatChoices) starts with no marks either")
  db.clearStressMarks(doc: "Collected.md")
  check(db.stressMarks(doc: "Collected.md").isEmpty, "clearing a whole document forgets all its marks")

  // A file with marks but no meter choice is still followed when renamed outside Marginalia, and its marks are
  // forgotten when another file takes its path.
  db.setStressMarks([WriterStress(stressed: true, word: 1, part: 0, of: 1)], doc: "Draft.md", line: woodsID)
  db.recordBeatFile(doc: "Draft.md", created: 100, opening: "the woods are lovely dark and deep")
  let moved = db.reconcileBeatChoices(doc: "Renamed.md", created: 100, opening: "the woods are lovely dark and deep",
                                      createdOf: { $0 == "Renamed.md" ? 100 : nil }, folder: { ["Renamed.md"] })
  check(moved == .adopted(from: "Draft.md") && db.stressMarks(doc: "Renamed.md")[woodsID] != nil && db.stressMarks(doc: "Draft.md").isEmpty,
        "marks alone go with a file renamed outside Marginalia (\(moved))")
  let dropped = db.reconcileBeatChoices(doc: "Renamed.md", created: 200, opening: "something else entirely",
                                        createdOf: { $0 == "Renamed.md" ? 200 : nil }, folder: { ["Renamed.md"] })
  check(dropped == .dropped && db.stressMarks(doc: "Renamed.md").isEmpty,
        "a different file at the path doesn't inherit the old file's marks (\(dropped))")

  // Which lines marks can belong to.
  let doc = BeatDocument("# Poem\n\n\(shall)\n<!-- note -->\n\(woods)<br>second part\n")
  check(doc.verseLines == [shall, woods, "second part"], "verseLines: the lines as scanned, <br> parts apart (\(doc.verseLines))")
}
