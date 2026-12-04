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
  /// stored under, each with its poem's first line, so `BeatDocument.matchSections` keeps each with its poem when
  /// another poem of the same name is added or removed above it. Kept up to date while the writer types
  /// (`BeatDocument.keptCurrent`), and stored a moment later (`scheduleSave`).
  private var choices: [String: StoredChoice] = [:]
  struct StoredChoice: Sendable, Equatable { let choice: BeatChoice; let opening: String }
  /// The poems' first lines when `choices` were last brought up to date with them (`BeatDocument.keptCurrent`).
  private var layout: BeatSectionLayout?
  private var scanner: MeterScanner?
  private var pending: Task<Void, Never>?
  private var generation = 0
  /// The writer's stress marks in this document, by the line they were stored with (`BeatLineAnchor`: its exact text,
  /// its neighbours, which copy of that text it was), each line's in the order set. Each mark names its word and
  /// syllable (`WriterStress`). Kept in the folder's database (`AppDatabase.stressMarks`). Marks whose line has changed
  /// stay here until the document is opened again (so undoing the change brings them back), then are forgotten.
  private var marks: [BeatLineAnchor: [WriterStress]] = [:]
  /// For the text the scans on show were made from: which stored line (a key of `marks`) each of its lines is
  /// (`BeatDocument.matchLines`).
  private var lineAnchors: [BeatLineID: BeatLineAnchor] = [:]
  /// What the folder's database holds for this document, as this model last read or wrote it. Changes made while the
  /// writer types are written only over this (`AppDatabase.replaceBeatChoices`, `replaceStressMarks`).
  private var storedChoices: [String: AppDatabase.BeatChoiceRow] = [:]
  private var storedMarks: [BeatLineAnchor: [WriterStress]] = [:]
  /// The document `choices` and `marks` were read for (its path; follows a rename made in the app).
  private var loadedDoc: String?
  private var saveTask: Task<Void, Never>?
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
    load()
    if shown { loadDictionary() }
  }

  // MARK: Events from the window

  func documentLoaded() {
    save()   // what was brought up to date for the document left (or for this one, before it changed on disk)
    load()
    selection = NSRange(location: 0, length: 0)
    lastKey = nil
    generation += 1
    if shown { refresh(now: true) }
  }

  private func load() {
    choices = loadChoices()
    marks = loadMarks()
    lineAnchors = [:]
    loadedDoc = app?.selected?.relativePath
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
      layout = doc.sectionLayout
    } else {
      choices[s.key] = c.map { StoredChoice(choice: $0, opening: "") }
    }
    if let app, let f = app.selected, let db = app.db {
      followRename(); save()
      let rows = choiceRows(choices)
      db.setBeatChoices(rows, doc: f.relativePath)
      storedChoices = rows
      // Note which file this is (so a file made later at this path doesn't inherit it).
      if let doc, let created = app.workspace?.created(f) {
        db.recordBeatFile(doc: f.relativePath, created: created.timeIntervalSince1970, opening: doc.opening)
      }
    }
    if choice != c { choice = c }
    refresh(now: true)
  }

  private func choiceRows(_ c: [String: StoredChoice]) -> [String: AppDatabase.BeatChoiceRow] {
    c.mapValues { AppDatabase.BeatChoiceRow(choice: $0.choice.storageKey, opening: $0.opening) }
  }

  /// This document's choices, after making sure they are this file's: a file renamed, deleted or made again in Finder
  /// or Obsidian keeps or loses its choices as it should (`AppDatabase.reconcileBeatChoices`). Choices are matched to
  /// the poems the document has now (`BeatDocument.matchSections`) and stored again under their keys now; choices for
  /// headings the document no longer has are forgotten.
  private func loadChoices() -> [String: StoredChoice] {
    storedChoices = [:]; layout = nil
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
    storedChoices = db.beatChoiceRows(doc: f.relativePath)
    layout = d.sectionLayout
    return rows.compactMapValues { r in BeatChoice(storageKey: r.choice).map { StoredChoice(choice: $0, opening: r.opening) } }
  }

  // MARK: Keeping the stored choices and marks up to date

  /// Stores, a second after the last change, what `refresh` brought up to date while the writer typed: the poems' first
  /// lines kept with the meter choices, and the neighbours kept with the marks. Not on every keystroke.
  private func scheduleSave() {
    saveTask?.cancel()
    saveTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled else { return }
      self?.followRename(); self?.save()
    }
  }

  /// A file renamed in the app keeps its choices and marks (the database moved them to its new path): they are the
  /// open file's from now on. (A file switched to is a different document: `documentLoaded` reads its own.)
  private func followRename() {
    guard let app, let path = app.selected?.relativePath, path != loadedDoc, let old = loadedDoc,
          !app.files.contains(where: { $0.relativePath == old }) else { return }
    loadedDoc = path
  }

  /// Writes any change waiting from `scheduleSave` now, for the document the choices and marks were read for. Each is
  /// written only over what this model last read or wrote there, so it never overwrites a change made elsewhere or
  /// writes under a path the file has left.
  private func save() {
    saveTask?.cancel(); saveTask = nil
    guard let doc = loadedDoc, let db = app?.db else { return }
    let rows = choiceRows(choices)
    if rows != storedChoices, db.replaceBeatChoices(rows, doc: doc, ifStill: storedChoices) { storedChoices = rows }
    if marks != storedMarks, db.replaceStressMarks(marks, doc: doc, ifStill: storedMarks) { storedMarks = marks }
  }

  // MARK: The writer's stress marks

  /// What a click or a menu item does to a syllable's mark.
  enum MarkChange { case cycle, stressed, light, dictionary }

  /// Sets the writer's mark on syllable `syllable` of shown line `line` (an index into `passage.lines` and `scans`).
  /// `.cycle` goes the dictionary's reading → stressed → light → the dictionary's reading. Kept in the folder's database
  /// with this line (its text, its neighbours now and which copy of it it is), by the syllable's word and its place in
  /// the word, so it stays on that syllable under any meter. Only the mark on this syllable is replaced; marks on any
  /// other syllable (shown or not under this meter) are kept. The passage is scanned again at once, the beats fitted
  /// around the marks.
  /// A click made on a scan that is out of date (the text changed a moment ago and the panel hasn't caught up) is not
  /// taken: the panel is brought up to date instead, and the writer clicks again on what it shows then.
  func changeMark(_ change: MarkChange, line: Int, syllable: Int) {
    guard let p = passage, p.lines.indices.contains(line), scans.indices.contains(line),
          scans[line].syllables.indices.contains(syllable) else { return }
    guard let app, app.text == scannedText, choice == scannedChoice else { refresh(now: true); return }
    let s = scans[line], id = p.id(ofLine: line), was = lineAnchors[id], had = was.flatMap { marks[$0] } ?? []
    // The writer's mark on this syllable now: the last of theirs that falls on it (as the scan places them).
    let current: Bool? = had.last { s.syllable(of: $0) == syllable }?.stressed
    let next: Bool?
    switch change {
    case .cycle: next = current == nil ? true : (current == true ? false : nil)
    case .stressed: next = true
    case .light: next = false
    case .dictionary: next = nil
    }
    let here = s.writerStress(true, atSyllable: syllable)
    // The marks that fall on this syllable now (whichever reading they were set in) give way; every other is kept.
    var lineMarks = had.filter { m in
      s.syllable(of: m) != syllable && !(m.word == here.word && m.part == here.part && m.of == here.of)
    }
    if let next { lineMarks.append(here.with(stressed: next)) }
    // Stored from now on with the line as it is now (its neighbours and copy number up to date), unless another line
    // on show already has its marks under that.
    let now = p.anchor(ofLine: line)
    let target = now == was || !lineAnchors.contains(where: { $0.key != id && $0.value == now }) ? now : (was ?? now)
    if let f = app.selected, let db = app.db {
      followRename(); save()   // anything waiting first, so the database holds the marks under the lines they're kept under here
      db.moveStressMarks(lineMarks, doc: f.relativePath, from: was, to: target)
      if let was { storedMarks[was] = nil }
      storedMarks[target] = lineMarks.isEmpty ? nil : lineMarks
      // Note which file the marks belong to (as a meter choice does), so they follow it if it's renamed elsewhere.
      if next != nil, let created = app.workspace?.created(f) {
        db.recordBeatFile(doc: f.relativePath, created: created.timeIntervalSince1970, opening: BeatDocument(app.text).opening)
      }
    }
    if let was { marks[was] = nil }
    marks[target] = lineMarks.isEmpty ? nil : lineMarks
    lineAnchors[id] = lineMarks.isEmpty ? nil : target
    refresh(now: true)
  }

  /// How many of the shown syllables carry the writer's mark.
  var shownMarkCount: Int { scans.reduce(0) { $0 + $1.writerMarks.count } }

  /// The stored lines (keys of `marks`) of the verse lines on show.
  private var shownAnchors: Set<BeatLineAnchor> {
    guard let p = passage else { return [] }
    return Set(p.lines.indices.filter { !p.lines[$0].isEmpty }.compactMap { lineAnchors[p.id(ofLine: $0)] })
  }

  /// How many marks the writer has kept on the shown lines, including any this meter's reading has no syllable for
  /// (a mark on the middle syllable of every, under a meter that reads ev'ry): those come back with a reading that has
  /// the syllable.
  var keptMarkCount: Int { shownAnchors.reduce(0) { $0 + (marks[$1]?.count ?? 0) } }

  /// The footer's note about marks on the shown lines that this reading leaves out (`BeatChoice.hiddenMarksNote`). Only
  /// when a meter (or plain stress) is chosen and the scans on show were made in it for these lines: never before the
  /// first scan arrives, nor when the dictionary is missing.
  var hiddenMarksNote: String? {
    guard let choice, choice == scannedChoice, let p = passage, !scans.isEmpty, scans.count == p.lines.count else { return nil }
    return choice.hiddenMarksNote(kept: keptMarkCount, shown: shownMarkCount)
  }

  /// Forgets the writer's marks on every shown line (the stanza at the cursor, or the selected lines), including any
  /// not shown under this meter. Other copies of the same line elsewhere keep theirs.
  func clearShownMarks() {
    let gone = shownAnchors
    guard !gone.isEmpty else { return }
    if let app, let f = app.selected, let db = app.db {
      followRename(); save()
      db.clearStressMarks(doc: f.relativePath, lines: gone)
      for a in gone { storedMarks[a] = nil }
    }
    for a in gone { marks[a] = nil }
    lineAnchors = lineAnchors.filter { !gone.contains($0.value) }
    refresh(now: true)
  }

  /// This document's marks, each matched to its line now (`BeatDocument.matchLines`). Marks kept for lines the
  /// document no longer has (changed or deleted, or fewer copies now) are forgotten. Marks whose line was found without
  /// doubt are stored again with its neighbours and copy number now.
  private func loadMarks() -> [BeatLineAnchor: [WriterStress]] {
    storedMarks = [:]
    guard let app, let f = app.selected, let db = app.db else { return [:] }
    let all = db.stressMarks(doc: f.relativePath)
    storedMarks = all
    guard !all.isEmpty else { return [:] }
    var kept: [BeatLineAnchor: [WriterStress]] = [:]
    for m in BeatDocument(app.text).matchLines(all.keys).values.sorted(by: { $0.now.copy < $1.now.copy || ($0.now.copy == $1.now.copy && $0.now.text < $1.now.text) }) {
      if m.clear && kept[m.now] == nil { kept[m.now] = all[m.stored] }
      else if kept[m.stored] == nil { kept[m.stored] = all[m.stored] }
    }
    if kept != all && db.replaceStressMarks(kept, doc: f.relativePath, ifStill: all) { storedMarks = kept }
    return kept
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

  /// What one refresh worked out off the main thread.
  private struct Worked: Sendable {
    let section: BeatSection
    let choice: BeatChoice?
    let passage: BeatPassage?
    let scans: [LineScan]?
    let fresh: Bool
    let pins: [Int: [Int: WriterStress]]
    /// The stored choices brought up to date with the poems now (nil: not certain, leave them), and the poems' first
    /// lines they were brought up to date with.
    let kept: [String: StoredChoice]?
    let layout: BeatSectionLayout?
    /// The stored lines of marks matched to the lines now.
    let lines: [BeatLineID: BeatLineMatch]
  }

  /// Works out the section, the passage and its scan off the main thread, a moment after the last keystroke or
  /// cursor move. Only the newest request is shown. On the way it matches the stored meter choices and the stored
  /// lines of the writer's marks to the text now, and keeps them up to date with it where the match is certain
  /// (stored a second later, `scheduleSave`).
  func refresh(now: Bool = false) {
    pending?.cancel()
    guard shown, let app, let path = app.selected?.relativePath else { clear(); return }
    followRename()
    let sameDoc = path == loadedDoc
    let text = app.text, sel = selection, choices = choices, scanner = scanner, marks = marks, layout = layout
    generation += 1
    let g = generation, reuse = lastKey, reused = scans
    pending = Task { [weak self] in
      if !now { try? await Task.sleep(for: .milliseconds(150)) }
      if Task.isCancelled { return }
      let work = Task.detached(priority: .userInitiated) { () -> Worked in
        let doc = BeatDocument(text)
        let section = doc.section(for: sel)
        // The stored choices matched to the poems as they are now (keys shift when a poem of the same name is added
        // or removed above), so a choice stays with its poem while the writer types.
        let choice = doc.matchSections(choices, opening: \.opening)[section.key]?.choice
        // Kept up to date with the poems' first lines, so a first line revised and then a poem of the same name added
        // above doesn't move the choice.
        let kept = !sameDoc || choices.isEmpty ? nil
          : doc.keptCurrent(choices, opening: \.opening, since: layout, reopened: { StoredChoice(choice: $0.choice, opening: $1) })
        let lines = marks.isEmpty ? [:] : doc.matchLines(marks.keys)
        let p = doc.passage(selection: sel, commonMetre: choice == .commonMetre)
        // The writer's marks for each shown line (by its place in the passage; each mark is placed by its word and
        // part, so its key only orders it: a later mark wins on a syllable two share).
        var pins: [Int: [Int: WriterStress]] = [:]
        if let p {
          for k in p.lines.indices where !p.lines[k].isEmpty {
            if let a = lines[p.id(ofLine: k)]?.stored, let m = marks[a], !m.isEmpty {
              pins[k] = Dictionary(uniqueKeysWithValues: m.enumerated().map { ($0.offset, $0.element) })
            }
          }
        }
        let worked = { (s: [LineScan]?, fresh: Bool) in
          Worked(section: section, choice: choice, passage: p, scans: s, fresh: fresh, pins: pins, kept: kept,
                 layout: kept == nil ? nil : doc.sectionLayout, lines: lines)
        }
        guard let p, let choice, let scanner else { return worked(nil, false) }
        if let reuse, reuse.lines == p.lines, reuse.choice == choice, reuse.pins == pins { return worked(reused, false) }
        return worked(scanner.scanPassage(p.lines, choice: choice, pinned: pins), true)
      }
      let w = await work.value
      guard let self, g == self.generation, !Task.isCancelled else { return }
      if self.section != w.section { self.section = w.section }
      if self.choice != w.choice { self.choice = w.choice }
      if self.passage != w.passage { self.passage = w.passage; if !self.pieceTargets.isEmpty { self.pieceTargets = [:] } }
      if let s = w.scans { if w.fresh { self.scans = s } } else if !self.scans.isEmpty { self.scans = [] }   // a reused scan is already on show
      if let p = w.passage, let choice = w.choice, w.scans != nil { self.lastKey = (p.lines, choice, w.pins) } else { self.lastKey = nil }
      self.scannedText = text; self.scannedChoice = w.choice
      self.keepUp(w, sameDoc: sameDoc)
    }
  }

  /// After a refresh: which stored line each line now is, and the stored choices and lines brought up to date where
  /// the match was certain (a mark's line: no other free copy fitted as well; a choice: `BeatDocument.keptCurrent`).
  private func keepUp(_ w: Worked, sameDoc: Bool) {
    var anchors: [BeatLineID: BeatLineAnchor] = [:], changed = false
    for (id, m) in w.lines {
      if sameDoc, m.clear, m.now != m.stored, marks[m.now] == nil, let v = marks.removeValue(forKey: m.stored) {
        marks[m.now] = v; anchors[id] = m.now; changed = true
      } else {
        anchors[id] = m.stored
      }
    }
    lineAnchors = anchors
    if sameDoc, let kept = w.kept {
      if kept != choices { choices = kept; changed = true }
      layout = w.layout
    }
    if changed { scheduleSave() }
  }
}
