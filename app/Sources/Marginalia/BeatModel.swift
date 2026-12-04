import AppKit
import MarginaliaKit
import SwiftUI

/// The beat view (Phase D; DECISIONS 2026-12-03). The writer picks the meter for each poem (the section under a heading,
/// or the whole document when it has none); the app then marks each syllable of the stanza at the cursor, or of the
/// selected lines, in that meter. It never names a meter on its own and never touches the text: it reads the document
/// and the cursor, nothing else.
/// The writer can also set a syllable's stress themselves (DECISIONS 2026-12-04, "This line only"): their marks are
/// kept per line in the folder's database (never in the file), the beats are fitted around them, and a line whose
/// text changes loses them.
@MainActor final class BeatModel: ObservableObject {
  enum DictionaryState: Equatable { case notLoaded, loading, ready, missing(String) }

  /// The panel is open. Kept between launches.
  @Published var shown: Bool {
    didSet {
      guard shown != oldValue else { return }
      UserDefaults.standard.set(shown, forKey: Pref.beats)
      if shown { loadDictionary(); refresh(now: true) } else { pending?.cancel(); clear() }
    }
  }
  /// The section the cursor or selection is in. Nil until first worked out.
  @Published private(set) var section: BeatSection?
  /// The writer's choice for that section; nil until they make one (then nothing is scanned).
  @Published private(set) var choice: BeatChoice?
  /// What's on show: the passage and one scan per line ("" lines come back as stanza breaks).
  @Published private(set) var passage: BeatPassage?
  @Published private(set) var scans: [LineScan] = []
  @Published private(set) var dictionary: DictionaryState = .notLoaded
  /// For a piece of a shown line that holds more than one syllable (a letter said as several, like w): which of its
  /// syllables a click or a key acts on, chosen with the arrow keys. By line, then by the piece's first syllable.
  /// Forgotten when another passage is shown.
  @Published var pieceTargets: [Int: [Int: Int]] = [:]

  private weak var app: AppModel?
  private var selection = NSRange(location: 0, length: 0)
  /// This document's choices, kept in the folder's database (they follow a renamed file): by the section key they were
  /// stored under, each with its poem's first line then, so `BeatDocument.matchSections` keeps each with its poem when
  /// another poem of the same name is added or removed above it.
  private var choices: [String: StoredChoice] = [:]
  struct StoredChoice: Sendable, Equatable { let choice: BeatChoice; let opening: String }
  private var scanner: MeterScanner?
  private var pending: Task<Void, Never>?
  private var generation = 0
  /// The writer's stress marks in this document, by line (`BeatLineID`: its exact text, and which copy of that text it
  /// is), each line's in the order set. Each mark names its word and syllable (`WriterStress`). Kept in the folder's
  /// database (`AppDatabase.stressMarks`).
  private var marks: [BeatLineID: [WriterStress]] = [:]
  /// The last scan's input, so moving the cursor inside the same stanza doesn't scan it again.
  private var lastKey: (lines: [String], choice: BeatChoice, pins: [Int: [Int: WriterStress]])?
  /// The document text and choice the scans on show were made from. A click on a syllable is only taken while they
  /// are still the document's and the poem's (`changeMark`): after a keystroke the panel shows the old scan for a
  /// moment, and a mark set on it could land on a line that no longer has that text.
  private var scannedText: String?
  private var scannedChoice: BeatChoice?

  init(app: AppModel) {
    self.app = app
    shown = UserDefaults.standard.bool(forKey: Pref.beats)
    choices = loadChoices()
    marks = loadMarks()
    if shown { loadDictionary() }
  }

  // MARK: Events from the window

  func documentLoaded() {
    choices = loadChoices()
    marks = loadMarks()
    selection = NSRange(location: 0, length: 0)
    lastKey = nil
    if shown { refresh(now: true) }
  }

  /// Every keystroke. Does nothing while the panel is closed (drafting must not pay for it).
  func textChanged() { if shown { refresh() } }

  func selectionChanged(_ r: NSRange) {
    guard r != selection else { return }
    selection = r
    if shown { refresh() }
  }

  /// The writer's choice for the section the cursor or selection is in (a selection's section is that of its first
  /// verse line, as the passage shows it). Worked out here and now, not taken from the last refresh, which can lag a
  /// cursor move by a moment (a choice must never land on the poem just left).
  func choose(_ c: BeatChoice?) {
    let doc = app.map { BeatDocument($0.text) }
    let s = doc?.section(for: selection) ?? section ?? .top(documentHasHeadings: false)
    if section != s { section = s }
    if let doc {
      // The stored choices, matched to the poems as the document has them now (a poem of the same name added above
      // shifts the keys of those below), each with its poem's first line now. Choices for poems the document no longer
      // has are forgotten, so a later heading with an old name starts with none.
      var now = doc.matchSections(choices, opening: \.opening)
      for (k, v) in now { now[k] = StoredChoice(choice: v.choice, opening: doc.opening(ofSection: k)) }
      now[s.key] = c.map { StoredChoice(choice: $0, opening: doc.opening(ofSection: s.key)) }
      choices = now
    } else {
      choices[s.key] = c.map { StoredChoice(choice: $0, opening: "") }
    }
    if let app, let f = app.selected, let db = app.db {
      db.setBeatChoices(choices.mapValues { AppDatabase.BeatChoiceRow(choice: $0.choice.storageKey, opening: $0.opening) },
                        doc: f.relativePath)
      // Note which file this is (so a file made later at this path doesn't inherit it).
      if let doc, let created = app.workspace?.created(f) {
        db.recordBeatFile(doc: f.relativePath, created: created.timeIntervalSince1970, opening: doc.opening)
      }
    }
    if choice != c { choice = c }
    refresh(now: true)
  }

  /// This document's choices, after making sure they are this file's: a file renamed, deleted or made again in Finder
  /// or Obsidian keeps or loses its choices as it should (`AppDatabase.reconcileBeatChoices`). Choices are matched to
  /// the poems the document has now (`BeatDocument.matchSections`) and stored again under their keys now; choices for
  /// headings the document no longer has are forgotten.
  private func loadChoices() -> [String: StoredChoice] {
    guard let app, let f = app.selected, let db = app.db else { return [:] }
    // Read the document only when it's needed (a file with no meter choices, such as an essay, costs two lookups).
    var parsed: BeatDocument?
    func doc() -> BeatDocument {
      if let parsed { return parsed }
      let d = BeatDocument(app.text); parsed = d; return d
    }
    if let ws = app.workspace, let created = ws.created(f) {
      db.reconcileBeatChoices(doc: f.relativePath, created: created.timeIntervalSince1970, opening: doc().opening,
                              createdOf: { ws.created(relativePath: $0)?.timeIntervalSince1970 },
                              folder: { app.files.map(\.relativePath) })
    }
    let stored = db.beatChoiceRows(doc: f.relativePath)
    guard !stored.isEmpty else { return [:] }
    let d = doc()
    var rows = d.matchSections(stored, opening: \.opening)
    for (k, r) in rows { rows[k] = AppDatabase.BeatChoiceRow(choice: r.choice, opening: d.opening(ofSection: k)) }
    db.setBeatChoices(rows, doc: f.relativePath)
    return rows.compactMapValues { r in BeatChoice(storageKey: r.choice).map { StoredChoice(choice: $0, opening: r.opening) } }
  }

  // MARK: The writer's stress marks

  /// What a click or a menu item does to a syllable's mark.
  enum MarkChange { case cycle, stressed, light, dictionary }

  /// Sets the writer's mark on syllable `syllable` of shown line `line` (an index into `passage.lines` and `scans`).
  /// `.cycle` goes the dictionary's reading → stressed → light → the dictionary's reading. Kept in the folder's database
  /// for this line (its text and which copy of it it is), by the syllable's word and its place in the word, so it stays
  /// on that syllable under any meter. Only the mark on this syllable is replaced; marks on any other syllable (shown
  /// or not under this meter) are kept. The passage is scanned again at once, the beats fitted around the marks.
  /// A click made on a scan that is out of date (the text changed a moment ago and the panel hasn't caught up) is not
  /// taken: the panel is brought up to date instead, and the writer clicks again on what it shows then.
  func changeMark(_ change: MarkChange, line: Int, syllable: Int) {
    guard let p = passage, p.lines.indices.contains(line), scans.indices.contains(line),
          scans[line].syllables.indices.contains(syllable) else { return }
    guard let app, app.text == scannedText, choice == scannedChoice else { refresh(now: true); return }
    let s = scans[line], id = p.id(ofLine: line)
    // The writer's mark on this syllable now: the last of theirs that falls on it (as the scan places them).
    let current: Bool? = (marks[id] ?? []).last { s.syllable(of: $0) == syllable }?.stressed
    let next: Bool?
    switch change {
    case .cycle: next = current == nil ? true : (current == true ? false : nil)
    case .stressed: next = true
    case .light: next = false
    case .dictionary: next = nil
    }
    let here = s.writerStress(true, atSyllable: syllable)
    // The marks that fall on this syllable now (whichever reading they were set in) give way; every other is kept.
    var lineMarks = (marks[id] ?? []).filter { m in
      s.syllable(of: m) != syllable && !(m.word == here.word && m.part == here.part && m.of == here.of)
    }
    if let next { lineMarks.append(here.with(stressed: next)) }
    marks[id] = lineMarks.isEmpty ? nil : lineMarks
    if let f = app.selected, let db = app.db {
      db.setStressMarks(lineMarks, doc: f.relativePath, line: id)
      // Note which file the marks belong to (as a meter choice does), so they follow it if it's renamed elsewhere.
      if next != nil, let created = app.workspace?.created(f) {
        db.recordBeatFile(doc: f.relativePath, created: created.timeIntervalSince1970, opening: BeatDocument(app.text).opening)
      }
    }
    refresh(now: true)
  }

  /// How many of the shown syllables carry the writer's mark.
  var shownMarkCount: Int { scans.reduce(0) { $0 + $1.writerMarks.count } }

  /// How many marks the writer has kept on the shown lines, including any this meter's reading has no syllable for
  /// (a mark on the middle syllable of every, under a meter that reads ev'ry): those come back with a reading that has
  /// the syllable.
  var keptMarkCount: Int {
    guard let p = passage else { return 0 }
    return Set(p.lines.indices.filter { !p.lines[$0].isEmpty }.map { p.id(ofLine: $0) }).reduce(0) { $0 + (marks[$1]?.count ?? 0) }
  }

  /// Forgets the writer's marks on every shown line (the stanza at the cursor, or the selected lines), including any
  /// not shown under this meter. Other copies of the same line elsewhere keep theirs.
  func clearShownMarks() {
    guard let p = passage else { return }
    let ids = Set(p.lines.indices.filter { !p.lines[$0].isEmpty }.map { p.id(ofLine: $0) })
    for id in ids { marks[id] = nil }
    if let app, let f = app.selected, let db = app.db { db.clearStressMarks(doc: f.relativePath, lines: ids) }
    refresh(now: true)
  }

  /// This document's marks. Marks kept for lines the document no longer has (changed or deleted) are forgotten.
  private func loadMarks() -> [BeatLineID: [WriterStress]] {
    guard let app, let f = app.selected, let db = app.db else { return [:] }
    var all = db.stressMarks(doc: f.relativePath)
    guard !all.isEmpty else { return [:] }
    let keep = BeatDocument(app.text).verseLineIDs
    if all.keys.contains(where: { !keep.contains($0) }) {
      db.pruneStressMarks(doc: f.relativePath, keep: keep)
      all = all.filter { keep.contains($0.key) }
    }
    return all
  }

  private func clear() {
    if passage != nil { passage = nil }
    if !scans.isEmpty { scans = [] }
    lastKey = nil
    scannedText = nil
  }

  // MARK: Scanning

  /// The pronouncing dictionary ships inside the app (Contents/Resources/cmudict.idx); a build run from the
  /// command line falls back to the copy in the build kit.
  private func loadDictionary() {
    guard dictionary == .notLoaded else { return }
    dictionary = .loading
    Task.detached(priority: .userInitiated) {
      let bundled = Bundle.main.url(forResource: "cmudict", withExtension: "idx")
      let url = bundled ?? URL(fileURLWithPath: PronouncingDictionary.defaultIndexPath)
      let result: Result<MeterScanner, Error> = Result { MeterScanner(dictionary: try PronouncingDictionary(indexURL: url)) }
      await MainActor.run { [weak self] in
        guard let self else { return }
        switch result {
        case .success(let s): self.scanner = s; self.dictionary = .ready; self.refresh(now: true)
        case .failure(let e): self.dictionary = .missing("\(url.lastPathComponent): \(e.localizedDescription)")
        }
      }
    }
  }

  /// Works out the section, the passage and its scan off the main thread, a moment after the last keystroke or
  /// cursor move. Only the newest request is shown.
  func refresh(now: Bool = false) {
    pending?.cancel()
    guard shown, let app, app.selected != nil else { clear(); return }
    let text = app.text, sel = selection, choices = choices, scanner = scanner, marks = marks
    generation += 1
    let g = generation, reuse = lastKey, reused = scans
    pending = Task { [weak self] in
      if !now { try? await Task.sleep(for: .milliseconds(150)) }
      if Task.isCancelled { return }
      let work = Task.detached(priority: .userInitiated) { () -> (BeatSection, BeatChoice?, BeatPassage?, [LineScan]?, Bool, [Int: [Int: WriterStress]]) in
        let doc = BeatDocument(text)
        let section = doc.section(for: sel)
        // The stored choices matched to the poems as they are now (keys shift when a poem of the same name is added
        // or removed above), so a choice stays with its poem while the writer types.
        let choice = doc.matchSections(choices, opening: \.opening)[section.key]?.choice
        let p = doc.passage(selection: sel, commonMetre: choice == .commonMetre)
        guard let p, let choice, let scanner else { return (section, choice, p, nil, false, [:]) }
        // The writer's marks for each shown line (by its place in the passage; each mark is placed by its word and
        // part, so its key only orders it: a later mark wins on a syllable two share).
        var pins: [Int: [Int: WriterStress]] = [:]
        for k in p.lines.indices where !p.lines[k].isEmpty {
          if let m = marks[p.id(ofLine: k)], !m.isEmpty { pins[k] = Dictionary(uniqueKeysWithValues: m.enumerated().map { ($0.offset, $0.element) }) }
        }
        if let reuse, reuse.lines == p.lines, reuse.choice == choice, reuse.pins == pins {
          return (section, choice, p, reused, false, pins)
        }
        return (section, choice, p, scanner.scanPassage(p.lines, choice: choice, pinned: pins), true, pins)
      }
      let (section, choice, p, s, fresh, pins) = await work.value
      guard let self, g == self.generation, !Task.isCancelled else { return }
      if self.section != section { self.section = section }
      if self.choice != choice { self.choice = choice }
      if self.passage != p { self.passage = p; if !self.pieceTargets.isEmpty { self.pieceTargets = [:] } }
      if let s { if fresh { self.scans = s } } else if !self.scans.isEmpty { self.scans = [] }   // a reused scan is already on show
      if let p, let choice, s != nil { self.lastKey = (p.lines, choice, pins) } else { self.lastKey = nil }
      self.scannedText = text; self.scannedChoice = choice
    }
  }
}
