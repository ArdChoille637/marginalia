import AppKit
import MarginaliaKit
import SwiftUI

/// The beat view (Phase D; DECISIONS 2026-12-03). The writer picks the meter for each poem (the section under a heading,
/// or the whole document when it has none); the app then marks each syllable of the stanza at the cursor, or of the
/// selected lines, in that meter. It never names a meter on its own and never touches the text: it reads the document
/// and the cursor, nothing else.
/// The writer can also set a syllable's stress themselves (DECISIONS 2026-12-04, "This line only"): their marks are
/// kept per line in the folder's database (never in the file), the beats are fitted around them, and a line whose
/// text changes loses them. While the document is open the marks follow the editor's own edits (`textEdited`), never a
/// guess from the text; when unsure, a mark is dropped rather than shown on a line the writer didn't mark.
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
  /// This document's choices, kept in the folder's database (they follow a renamed file): by the section key of their
  /// poem, each with its poem's first line, so a choice stays with its poem when another poem of the same name is added
  /// or removed above it. Brought up to date with the poems while the panel is open (`BeatDocument.keepChoices`: each
  /// choice on its own; one whose poem is gone, or that can't be placed for certain, is dropped), and stored a moment
  /// later (`scheduleSave`).
  private var choices: [String: StoredChoice] = [:]
  struct StoredChoice: Sendable, Equatable { let choice: BeatChoice; let opening: String }
  /// The poems' first lines when `choices` were last brought up to date with them.
  private var layout: BeatSectionLayout?
  private var scanner: MeterScanner?
  private var pending: Task<Void, Never>?
  private var generation = 0
  /// The writer's stress marks on this document's lines. Each line is kept by its place in the text and moved by the
  /// editor's own edits (`textEdited`): a line the writer changes loses its marks at once, a deleted line takes them
  /// with it, and no other line ever takes them. Nothing is matched while the document is open. Read from the folder's
  /// database when the document is opened (`BeatMarkedLines(placing:in:)`); a change the writer makes is written at
  /// once, and the lines' stored forms (their neighbours now) a second after typing stops (`scheduleAnchor`).
  private var marks = BeatMarkedLines()
  /// Goes up whenever the marks or the lines they are on change (an edit, a click, a clear, the document read again),
  /// not when only their stored forms are brought up to date. Work started on an older version is not used.
  private var marksVersion = 0
  /// The text the marks' places are in.
  private var marksText = ""
  /// The length of the text after the editor's last edit, until `textChanged` takes the text; and whether an edit
  /// didn't fit the marks. Either way off means the marks lost track of their lines: they are read again.
  private var editLength: Int?
  private var lostTrack = false
  /// The marks' stored forms are out of date with the text (`scheduleAnchor` brings them up to date).
  private var anchorsStale = false
  private var anchorTask: Task<Void, Never>?
  /// What the folder's database holds for this document, as this model last read or wrote it. Changes made in the
  /// background are written only over this (`AppDatabase.replaceBeatChoices`, `replaceStressLines`).
  private var storedChoices: [String: AppDatabase.BeatChoiceRow] = [:]
  private var storedMarks: [BeatLineAnchor: AppDatabase.StressLine] = [:]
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
  /// For the passage on show, as scanned: each entry's line by its place (nil for a stanza break) and its stored form
  /// then; that text's layout key; how many of the writer's marks the scans were made with, and from which version.
  private var shownRefs: [BeatLineRef?] = []
  private var shownAnchors: [BeatLineAnchor?] = []
  private var shownLayout = ""
  private var scannedMarkCount = 0
  private var scannedVersion = -1

  init(app: AppModel) {
    self.app = app
    shown = UserDefaults.standard.bool(forKey: Pref.beats)
    load()
    if shown { loadDictionary() }
  }

  // MARK: Events from the window

  func documentLoaded() {
    settleMarks(); save()   // what was brought up to date for the document left (or for this one, before it changed on disk)
    load()
    selection = NSRange(location: 0, length: 0)
    lastKey = nil
    generation += 1
    if shown { refresh(now: true) }
  }

  private func load() {
    choices = loadChoices()
    loadMarks()
    loadedDoc = app?.selected?.relativePath
  }

  /// The editor's own edit, as its text storage reports it (`NSTextStorage.editedRange`, `changeInLength`), with the
  /// text after it. Comes just before `textChanged`. Moves the writer's marks with their lines (`BeatMarkedLines.edit`):
  /// a line the edit touched loses its marks. Free when the document has no marks.
  func textEdited(_ text: NSString, editedRange: NSRange, changeInLength: Int) {
    editLength = text.length
    guard !marks.isEmpty else { return }
    if !marks.edit(in: text, editedRange: editedRange, changeInLength: changeInLength) { lostTrack = true }
    marksVersion += 1
    anchorsStale = true
  }

  /// Every keystroke. Keeps the marks with the text (even with the panel closed; nothing to do when there are none);
  /// the rest waits while the panel is closed (drafting must not pay for it).
  func textChanged() {
    syncMarks()
    if shown { refresh() }
  }

  func selectionChanged(_ r: NSRange) {
    guard r != selection else { return }
    selection = r
    if shown { refresh() }
  }

  /// Writes anything waiting now (the app is quitting).
  func flush() { settleMarks(); followRename(); save() }

  /// The writer's choice for the section the cursor or selection is in (a selection's section is that of its first
  /// verse line, as the passage shows it). Worked out here and now, not taken from the last refresh, which can lag a
  /// cursor move by a moment (a choice must never land on the poem just left).
  func choose(_ c: BeatChoice?) {
    let doc = app.map { BeatDocument($0.text) }
    let s = doc?.section(for: selection) ?? section ?? .top(documentHasHeadings: false)
    if section != s { section = s }
    if let doc {
      // The other choices, brought up to date with the poems now (a poem of the same name added above shifts the keys
      // of those below; a poem that's gone takes its choice with it), each with its poem's first line now.
      var now = layout == nil ? doc.matchSections(choices, opening: \.opening)
        : doc.keepChoices(choices, opening: \.opening, since: layout, reopened: { StoredChoice(choice: $0.choice, opening: $1) })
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

  /// Stores, a second after the last change, the meter choices as `refresh` brought them up to date while the writer
  /// typed. Not on every keystroke.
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

  /// Writes any change waiting from `scheduleSave` or `scheduleAnchor` now, for the document the choices and marks were
  /// read for. Each is written only over what this model last read or wrote there, so it never overwrites a change made
  /// elsewhere or writes under a path the file has left.
  private func save() {
    saveTask?.cancel(); saveTask = nil
    guard let doc = loadedDoc, let db = app?.db else { return }
    let rows = choiceRows(choices)
    if rows != storedChoices, db.replaceBeatChoices(rows, doc: doc, ifStill: storedChoices) { storedChoices = rows }
    let lines = marks.stored
    if lines != storedMarks, db.replaceStressLines(lines, doc: doc, ifStill: storedMarks) { storedMarks = lines }
  }

  // MARK: The writer's stress marks

  /// This document's marks, put back on its lines (`BeatMarkedLines(placing:in:)`: a stored line goes back to its own
  /// line when the document's verse lines are as they were stored, else only to the one line with its text and both
  /// neighbours; the rest are dropped), and stored again with their lines now.
  private func loadMarks() {
    anchorTask?.cancel(); anchorTask = nil
    marksVersion += 1
    editLength = nil; lostTrack = false; anchorsStale = false
    marks = BeatMarkedLines(); storedMarks = [:]
    marksText = app?.text ?? ""
    guard let app, let f = app.selected, let db = app.db else { return }
    let all = db.stressLines(doc: f.relativePath)
    storedMarks = all
    guard !all.isEmpty else { return }
    marks = BeatMarkedLines(placing: all, in: BeatDocument(app.text))
    let lines = marks.stored
    if lines != all, db.replaceStressLines(lines, doc: f.relativePath, ifStill: all) { storedMarks = lines }
  }

  /// After a text change: the marks moved with the editor's edit (`textEdited`) are now in this text. If no edit came,
  /// or it didn't fit, the marks lost track of their lines, and are read again from the database (placed only where
  /// certain).
  private func syncMarks() {
    guard let app else { return }
    let edited = editLength, lost = lostTrack
    editLength = nil; lostTrack = false
    // An edit that didn't fit has already cleared the marks (`BeatMarkedLines.edit`), so `lost` is checked on its own.
    if lost || (!marks.isEmpty && edited != (app.text as NSString).length) {
      followRename(); loadMarks()
      return
    }
    marksText = app.text
    if anchorsStale { scheduleAnchor() }   // also when an edit took the last marked line (stored as none a second later)
  }

  /// A second after the text last changed, brings the marks' stored forms up to date with it (each marked line's
  /// neighbours and copy number now: `BeatMarkedLines.reanchor`) and stores them. Off the main thread; not used if the
  /// marks or their lines changed meanwhile.
  private func scheduleAnchor() {
    anchorTask?.cancel()
    let snapshot = marks, text = marksText, version = marksVersion
    anchorTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled else { return }
      let done = await Task.detached(priority: .utility) { () -> BeatMarkedLines in
        var m = snapshot
        m.reanchor(BeatDocument(text))
        return m
      }.value
      guard let self, !Task.isCancelled, self.marksVersion == version else { return }
      self.marks = done; self.anchorsStale = false
      self.followRename(); self.save()
    }
  }

  /// Brings the marks' stored forms up to date now, if they are behind (before the document is left or the app quits).
  private func settleMarks() {
    guard anchorsStale else { return }
    anchorTask?.cancel(); anchorTask = nil
    if !marks.isEmpty { marks.reanchor(BeatDocument(marksText)) }
    anchorsStale = false
  }

  /// Writes all of this document's marks now (after the writer changed some).
  private func writeMarks() {
    guard let app, let f = app.selected, let db = app.db else { return }
    followRename(); save()   // a waiting meter choice first
    let lines = marks.stored
    db.replaceStressLines(lines, doc: f.relativePath, ifStill: nil)
    storedMarks = lines
    if anchorsStale { scheduleAnchor() }   // what was waiting was for the marks before this change
  }

  /// What a click or a menu item does to a syllable's mark.
  enum MarkChange { case cycle, stressed, light, dictionary }

  /// Sets the writer's mark on syllable `syllable` of shown line `line` (an index into `passage.lines` and `scans`).
  /// `.cycle` goes the dictionary's reading → stressed → light → the dictionary's reading. Kept with this line (its
  /// place in the text while the document is open; in the database, its text, its neighbours now and which copy of it
  /// it is), by the syllable's word and its place in the word, so it stays on that syllable under any meter. Only the
  /// mark on this syllable is replaced; marks on any other syllable (shown or not under this meter) are kept. The
  /// passage is scanned again at once, the beats fitted around the marks.
  /// A click made on a scan that is out of date (the text changed a moment ago and the panel hasn't caught up) is not
  /// taken: the panel is brought up to date instead, and the writer clicks again on what it shows then.
  func changeMark(_ change: MarkChange, line: Int, syllable: Int) {
    guard let p = passage, p.lines.indices.contains(line), scans.indices.contains(line),
          scans[line].syllables.indices.contains(syllable) else { return }
    guard let app, app.text == scannedText, choice == scannedChoice, shownRefs.indices.contains(line),
          let ref = shownRefs[line], let anchor = shownAnchors[line] else { refresh(now: true); return }
    let s = scans[line], had = marks.marks(at: ref, text: p.lines[line]) ?? []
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
    marks.set(lineMarks, at: ref, text: p.lines[line], anchor: anchor, layout: shownLayout)
    marksVersion += 1
    writeMarks()
    // Note which file the marks belong to (as a meter choice does), so they follow it if it's renamed elsewhere.
    if next != nil, let f = app.selected, let db = app.db, let created = app.workspace?.created(f) {
      db.recordBeatFile(doc: f.relativePath, created: created.timeIntervalSince1970, opening: BeatDocument(app.text).opening)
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
    return p.lines.indices.reduce(0) { n, k in
      guard shownRefs.indices.contains(k), let ref = shownRefs[k], let m = marks.marks(at: ref, text: p.lines[k]) else { return n }
      return n + m.count
    }
  }

  /// The footer's note about marks on the shown lines that this reading leaves out (`BeatChoice.hiddenMarksNote`). Only
  /// when a meter (or plain stress) is chosen and the scans on show are current: made in that choice, for this text and
  /// with the marks as they are now. So never before the first scan arrives, nor when the dictionary is missing, nor
  /// for the moment between a click and its rescan. It compares the marks those scans were made with to those they show.
  var hiddenMarksNote: String? {
    guard let choice, choice == scannedChoice, let p = passage, !scans.isEmpty, scans.count == p.lines.count,
          scannedVersion == marksVersion, let app, app.text == scannedText else { return nil }
    return choice.hiddenMarksNote(kept: scannedMarkCount, shown: shownMarkCount)
  }

  /// Forgets the writer's marks on every shown line (the stanza at the cursor, or the selected lines), including any
  /// not shown under this meter. Other copies of the same line elsewhere keep theirs. Like a click, only taken on a
  /// panel that is up to date with the text.
  func clearShownMarks() {
    guard let p = passage, let app, app.text == scannedText else { refresh(now: true); return }
    var gone = false
    for k in p.lines.indices where shownRefs.indices.contains(k) {
      if let ref = shownRefs[k], marks.remove(at: ref) { gone = true }
    }
    guard gone else { return }
    marksVersion += 1
    writeMarks()
    refresh(now: true)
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
    /// The meter choices brought up to date with the poems now (nil: another document), and the poems' first lines.
    let kept: [String: StoredChoice]?
    let layout: BeatSectionLayout?
    /// Per passage entry: its line by its place, and its stored form now; the text's layout key; how many of the
    /// writer's marks the scan was made with, and the marks' version.
    let refs: [BeatLineRef?]
    let anchors: [BeatLineAnchor?]
    let layoutKey: String
    let pinCount: Int
    let version: Int
  }

  /// Works out the section, the passage and its scan off the main thread, a moment after the last keystroke or
  /// cursor move. Only the newest request is shown. On the way it brings the meter choices up to date with the poems
  /// (stored a second later, `scheduleSave`), and gives each shown line the writer's marks on it.
  func refresh(now: Bool = false) {
    pending?.cancel()
    guard shown, let app, let path = app.selected?.relativePath else { clear(); return }
    followRename()
    let sameDoc = path == loadedDoc
    let text = app.text, sel = selection, choices = choices, scanner = scanner, marks = marks, layout = layout
    let version = marksVersion
    generation += 1
    let g = generation, reuse = lastKey, reused = scans
    pending = Task { [weak self] in
      if !now { try? await Task.sleep(for: .milliseconds(150)) }
      if Task.isCancelled { return }
      let work = Task.detached(priority: .userInitiated) { () -> Worked in
        let doc = BeatDocument(text)
        let section = doc.section(for: sel)
        // The choices brought up to date with the poems as they are now (keys shift when a poem of the same name is
        // added or removed above; a choice whose poem is gone, or can't be told for certain, is dropped).
        let kept = sameDoc
          ? doc.keepChoices(choices, opening: \.opening, since: layout, reopened: { StoredChoice(choice: $0.choice, opening: $1) })
          : nil
        let choice = (kept ?? doc.matchSections(choices, opening: \.opening))[section.key]?.choice
        let p = doc.passage(selection: sel, commonMetre: choice == .commonMetre)
        // The writer's marks for each shown line (by its place in the passage; each mark is placed by its word and
        // part, so its key only orders it: a later mark wins on a syllable two share).
        var pins: [Int: [Int: WriterStress]] = [:], refs: [BeatLineRef?] = [], anchors: [BeatLineAnchor?] = [], count = 0
        if let p {
          for k in p.lines.indices {
            let ref = doc.ref(of: p, entry: k)
            refs.append(ref); anchors.append(ref == nil ? nil : p.anchor(ofLine: k))
            if let ref, let m = marks.marks(at: ref, text: p.lines[k]), !m.isEmpty {
              pins[k] = Dictionary(uniqueKeysWithValues: m.enumerated().map { ($0.offset, $0.element) })
              count += m.count
            }
          }
        }
        let key = p == nil ? "" : doc.layoutKey
        let worked = { (s: [LineScan]?, fresh: Bool) in
          Worked(section: section, choice: choice, passage: p, scans: s, fresh: fresh, pins: pins, kept: kept,
                 layout: kept == nil ? nil : doc.sectionLayout, refs: refs, anchors: anchors, layoutKey: key,
                 pinCount: count, version: version)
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

  /// After a refresh: where each shown line is, and the meter choices brought up to date with the poems.
  private func keepUp(_ w: Worked, sameDoc: Bool) {
    shownRefs = w.refs; shownAnchors = w.anchors; shownLayout = w.layoutKey
    scannedMarkCount = w.pinCount; scannedVersion = w.version
    if sameDoc, let kept = w.kept {
      if kept != choices { choices = kept; scheduleSave() }
      layout = w.layout
    }
  }
}
