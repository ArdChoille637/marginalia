import AppKit
import MarginaliaKit
import SwiftUI

/// The beat view (Phase D; DECISIONS 2026-12-03, 2026-12-04). The writer picks the meter for each poem (the section
/// under a heading, or the whole document when it has none); the app then marks each syllable of the stanza at the
/// cursor, or of the selected lines, in that meter. For a poem with no choice, the app suggests one, only when meter
/// detection is sure (DECISIONS 2026-12-04, "Only when confident"; `BeatDocument.reading`): it detects on the poem's
/// opening and scans the passage on show with that meter, shown as its suggestion, not the writer's choice; when not
/// sure it shows plain stress and why. The writer's choice always wins, and a suggestion is never stored: it is worked
/// out again from the text (kept in memory by opening only, `suggestions`). It never touches the text: it reads the
/// document and the cursor, nothing else.
/// The writer can also set a syllable's stress themselves (DECISIONS 2026-12-04, "This line only"): their marks are
/// kept per line in the folder's database (never in the file), the beats are fitted around them, and a line whose
/// text changes loses them.
/// While the document is open, the marks and the meter choices follow the editor's own edits (`textEdited`), whether
/// the panel is open or not, never a guess from the text: a mark stays with its line, a choice with its poem's heading
/// line and first verse line (reviews 5 and 6; for the lines above the first heading, their first verse line). So
/// while it is open a mark never shows on another line, nor a choice on another poem (a poem is all the lines under
/// its heading, lines added to it or joined to it included), unless an edit ever comes without its report: then they
/// are read again as when the document is opened. When the document is opened, they are put back by what the file
/// shows (`BeatMarkedLines(placing:in:)`, `BeatChosenPoems(placing:in:)`), and what doesn't fit is dropped. That can
/// still put one where the writer didn't set it, in the few cases the file alone can't tell apart, and only those: a
/// line deleted and the same words written again in its place, between the same lines; a poem replaced in another
/// program by one with the same heading and the same first line; and the like. `BeatLineID` and
/// `BeatChosenPoems(placing:in:)` list them exactly.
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
  /// The writer's choice for that section; nil until they make one (then the suggestion is shown).
  @Published private(set) var choice: BeatChoice?
  /// When the writer has no choice for the poem: the meter Marginalia suggests (detection's call on the poem's opening;
  /// sure, or not sure with its reason). Nil while the writer has a choice. Never stored.
  @Published private(set) var suggestion: BeatSuggestion?
  /// Entries of the passage scanned with plain stress under a sure suggestion (a title line detection set aside).
  @Published private(set) var plainEntries: Set<Int> = []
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
  /// This document's meter choices: the one for the lines above the first heading, and each poem's by its heading line
  /// (`BeatChosenPoems`), moved by the editor's edits. Kept in the folder's database (they follow a renamed file) as
  /// `choiceRows`: by each poem's section key, with its first line and how the poems of its name are laid out, worked
  /// out from the text a second after typing stops (`scheduleSettle`), or before the document is left.
  private var chosen = BeatChosenPoems()
  private var choiceRows: [String: AppDatabase.BeatChoiceRow] = [:]
  /// Goes up whenever the choices or the lines they are on change. Work started on an older version is not used.
  private var choicesVersion = 0
  private var scanner: MeterScanner?
  /// Detection's calls for this document's poems, by each poem's opening, in memory only (never stored): a poem is
  /// detected again only when its opening changes. Emptied when another document is opened.
  private var suggestions = BeatSuggestionCache()
  private var pending: Task<Void, Never>?
  private var generation = 0
  /// The writer's stress marks on this document's lines. Each line is kept by its place in the text and moved by the
  /// editor's own edits (`textEdited`): a line the writer changes loses its marks at once, a deleted line takes them
  /// with it, and no other line ever takes them. Nothing is matched while the document is open. Read from the folder's
  /// database when the document is opened (`BeatMarkedLines(placing:in:)`); a change the writer makes is written at
  /// once, and the lines' stored forms (their neighbours now) a second after typing stops (`scheduleSettle`).
  private var marks = BeatMarkedLines()
  /// Goes up whenever the marks or the lines they are on change (an edit, a click, a clear, the document read again),
  /// not when only their stored forms are brought up to date. Work started on an older version is not used.
  private var marksVersion = 0
  /// The text the marks' and choices' places are in.
  private var marksText = ""
  /// The length of the text after the editor's last edit, until `textChanged` takes the text; and whether an edit
  /// didn't fit. Either way off means the marks and choices lost track of their lines: they are read again.
  private var editLength: Int?
  private var lostTrack = false
  /// The stored forms of the marks (`BeatMarkedLines.reanchor`) and of the choices (`choiceRows`) are behind the text.
  private var stale = false
  private var settleTask: Task<Void, Never>?
  /// What the folder's database holds for this document, as this model last read or wrote it. Changes made in the
  /// background are written only over this (`AppDatabase.replaceBeatChoices`, `replaceStressLines`).
  private var storedChoices: [String: AppDatabase.BeatChoiceRow] = [:]
  private var storedMarks: [BeatLineAnchor: AppDatabase.StressLine] = [:]
  /// The document `chosen` and `marks` were read for (its path; follows a rename made in the app).
  private var loadedDoc: String?
  /// The last scan's input, so moving the cursor inside the same stanza doesn't scan it again (`choice`: what it was
  /// scanned with, the writer's or the suggestion's; `plain`: the title lines scanned plain under a suggestion).
  private var lastKey: (lines: [String], choice: BeatChoice, plain: Set<Int>, pins: [Int: [Int: WriterStress]])?
  /// The document text and choice the scans on show were made from (the writer's choice, and what they were scanned
  /// with: that choice or the suggestion's). A click on a syllable is only taken while they
  /// are still the document's and the poem's (`changeMark`): after a keystroke the panel shows the old scan for a
  /// moment, and a mark set on it could land on a line that no longer has that text.
  private var scannedText: String?
  private var scannedChoice: BeatChoice?
  private var scannedShown: BeatChoice?
  /// For the passage on show, as scanned: each entry's line by its place (nil for a stanza break), how the writer's
  /// marks are kept with it (`BeatDocument.key(at:)`), its stored form then and how many lines had its text; that
  /// text's layout key and first verse line; how many of the writer's marks the scans were made with, and from which
  /// version.
  private var shownRefs: [BeatLineRef?] = []
  private var shownKeys: [String?] = []
  private var shownAnchors: [BeatLineAnchor?] = []
  private var shownCopies: [Int] = []
  private var shownLayout = ""
  private var shownOpening = ""
  private var scannedMarkCount = 0
  private var scannedVersion = -1

  init(app: AppModel) {
    self.app = app
    shown = UserDefaults.standard.bool(forKey: Pref.beats)
    load(reconcile: true)
    if shown { loadDictionary() }
  }

  // MARK: Events from the window

  func documentLoaded() {
    settle(); save()   // what was brought up to date for the document left (or for this one, before it changed on disk)
    load(reconcile: true)
    selection = NSRange(location: 0, length: 0)
    lastKey = nil
    suggestions.removeAll()   // calls on the last document's poems: not kept past it
    generation += 1
    if shown { refresh(now: true) }
  }

  /// The editor's own edit, as its text storage reports it (`NSTextStorage.editedRange`, `changeInLength`), with the
  /// text after it. Comes just before `textChanged`. Moves the writer's marks with their lines
  /// (`BeatMarkedLines.edit`: a line the edit touched loses its marks) and each meter choice with its poem's heading
  /// line and first line (`BeatChosenPoems.edit`: a heading line the edit touched loses its choice; a first line
  /// revised in place keeps it), with the panel open or not. Free when the document has no marks and no choices.
  func textEdited(_ text: NSString, editedRange: NSRange, changeInLength: Int) {
    editLength = text.length
    if !marks.isEmpty {
      if !marks.edit(in: text, editedRange: editedRange, changeInLength: changeInLength) { lostTrack = true }
      marksVersion += 1
      stale = true
    }
    if !chosen.isEmpty {
      if !chosen.edit(in: text, editedRange: editedRange, changeInLength: changeInLength) { lostTrack = true }
      choicesVersion += 1
      stale = true
    }
  }

  /// Every keystroke. Keeps the marks and choices with the text (even with the panel closed; nothing to do when there
  /// are none); the rest waits while the panel is closed (drafting must not pay for it).
  func textChanged() {
    syncTracked()
    if shown { refresh() }
  }

  func selectionChanged(_ r: NSRange) {
    guard r != selection else { return }
    selection = r
    if shown { refresh() }
  }

  /// Writes anything waiting now (the app is quitting).
  func flush() { settle(); followRename(); save() }

  /// The writer's choice for the section the cursor or selection is in (a selection's section is that of its first
  /// verse line, as the passage shows it). Worked out here and now, not taken from the last refresh, which can lag a
  /// cursor move by a moment (a choice must never land on the poem just left). Written to the database at once.
  func choose(_ c: BeatChoice?) { choose(c, onlyIn: nil) }

  /// Keeps the meter Marginalia suggests as the writer's own choice for the poem (the panel's "Use this meter"): then
  /// it is stored like any choice (`choose`). Only a sure suggestion, on show for this text, and only for the poem it
  /// was made for: if the cursor has just moved to another poem, the panel catches up instead and nothing is chosen.
  func keepSuggestion() {
    guard choice == nil, let s = suggestion, s.sure, let shownFor = section, let app, app.text == scannedText else {
      refresh(now: true); return
    }
    choose(s.choice, onlyIn: shownFor)
  }

  /// `choose`; with `onlyIn`, only when the cursor or selection is still in that poem.
  private func choose(_ c: BeatChoice?, onlyIn: BeatSection?) {
    guard let app else { return }
    if app.text != marksText || editLength != nil { syncTracked() }
    let doc = BeatDocument(app.text)
    let s = doc.section(for: selection)
    if let onlyIn, onlyIn != s { refresh(now: true); return }
    if section != s { section = s }
    chosen.set(c, for: s, in: doc)
    choicesVersion += 1
    settle(with: doc)   // the stored forms brought up to date with the text now (one reading of it)
    if let f = app.selected, let db = app.db {
      followRename()
      db.setBeatChoices(choiceRows, doc: f.relativePath)   // the writer's own change: written whatever was stored
      storedChoices = db.beatChoiceRows(doc: f.relativePath)
      save()
      // Note which file this is (so a file made later at this path doesn't inherit it).
      if let created = app.workspace?.created(f) {
        db.recordBeatFile(doc: f.relativePath, created: created.timeIntervalSince1970, opening: doc.opening)
      }
    }
    if choice != c { choice = c }
    if c != nil, suggestion != nil { suggestion = nil; plainEntries = [] }   // the writer's choice wins at once
    refresh(now: true)
  }

  // MARK: Reading, keeping up to date and storing the choices and marks

  /// This document's choices and marks, read from the folder's database and put back on its poems and lines as they
  /// are now (by what the text shows, anything that doesn't fit dropped: `BeatChosenPoems(placing:in:)`,
  /// `BeatMarkedLines(placing:in:)`), then stored again as
  /// placed. The text is read once, and only if there is something to place. `reconcile`: first make sure they are
  /// this file's (a file renamed, deleted or made again in Finder or Obsidian keeps or loses them as it should:
  /// `AppDatabase.reconcileBeatChoices`).
  private func load(reconcile: Bool) {
    settleTask?.cancel(); settleTask = nil
    marksVersion += 1; choicesVersion += 1
    editLength = nil; lostTrack = false; stale = false
    marks = BeatMarkedLines(); chosen = BeatChosenPoems(); choiceRows = [:]
    storedMarks = [:]; storedChoices = [:]
    marksText = app?.text ?? ""
    guard let app, let f = app.selected, let db = app.db else { loadedDoc = app?.selected?.relativePath; return }
    loadedDoc = f.relativePath
    let text = marksText
    var parsed: BeatDocument?
    func doc() -> BeatDocument {
      if let parsed { return parsed }
      let d = BeatDocument(text); parsed = d; return d
    }
    if reconcile, let ws = app.workspace, let created = ws.created(f) {
      db.reconcileBeatChoices(doc: f.relativePath, created: created.timeIntervalSince1970, opening: doc().opening,
                              createdOf: { ws.created(relativePath: $0)?.timeIntervalSince1970 },
                              folder: { app.files.map(\.relativePath) })
    }
    let rows = db.beatChoiceRows(doc: f.relativePath)
    storedChoices = rows
    if !rows.isEmpty {
      chosen = BeatChosenPoems(placing: rows, in: doc())
      choiceRows = chosen.rows(in: doc())
      if choiceRows != rows, db.replaceBeatChoices(choiceRows, doc: f.relativePath, ifStill: rows) { storedChoices = choiceRows }
    }
    let all = db.stressLines(doc: f.relativePath)
    storedMarks = all
    if !all.isEmpty {
      marks = BeatMarkedLines(placing: all, in: doc())
      let lines = marks.stored
      if lines != all, db.replaceStressLines(lines, doc: f.relativePath, ifStill: all) { storedMarks = lines }
    }
  }

  /// After a text change: the marks and choices moved with the editor's edit (`textEdited`) are now in this text. If
  /// no edit came, or it didn't fit, they lost track of their lines, and are read again from the database (placed as
  /// when the document is opened).
  private func syncTracked() {
    guard let app else { return }
    let edited = editLength, lost = lostTrack
    editLength = nil; lostTrack = false
    // An edit that didn't fit has already cleared what it couldn't follow, so `lost` is checked on its own.
    if lost || ((!marks.isEmpty || !chosen.isEmpty) && edited != (app.text as NSString).length) {
      followRename(); load(reconcile: false)
      return
    }
    marksText = app.text
    if stale { scheduleSettle() }   // also when an edit took the last marked line (stored as none a second later)
  }

  /// A second after the text last changed, brings the stored forms up to date with it (each marked line's neighbours,
  /// copy number and number of copies now: `BeatMarkedLines.reanchor`; each chosen poem's section key, first line and
  /// layout now: `BeatChosenPoems.rows`) and stores them. Off the main thread, reading the text once; not used if the
  /// marks, the choices or their lines changed meanwhile.
  private func scheduleSettle() {
    settleTask?.cancel()
    let m = marks, c = chosen, text = marksText, mv = marksVersion, cv = choicesVersion
    settleTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled else { return }
      let done = await Task.detached(priority: .utility) { () -> (BeatMarkedLines, BeatChosenPoems, [String: AppDatabase.BeatChoiceRow]) in
        BeatModel.settled(m, c, m.isEmpty && c.isEmpty ? nil : BeatDocument(text))
      }.value
      guard let self, !Task.isCancelled, self.marksVersion == mv, self.choicesVersion == cv, self.marksText == text else { return }
      (self.marks, self.chosen, self.choiceRows) = done
      self.stale = false
      self.followRename(); self.save()
    }
  }

  /// The marks and choices with their stored forms brought up to date with `doc` (nil: there are none, so no text was
  /// read).
  nonisolated private static func settled(_ m: BeatMarkedLines, _ c: BeatChosenPoems, _ doc: BeatDocument?)
    -> (BeatMarkedLines, BeatChosenPoems, [String: AppDatabase.BeatChoiceRow]) {
    guard let doc else { return (m, c, [:]) }
    var m = m, c = c
    if !m.isEmpty { m.reanchor(doc) }
    c.settle(in: doc)
    return (m, c, c.rows(in: doc))
  }

  /// Brings the stored forms up to date now, if they are behind (before the document is left or the app quits): the
  /// text is read once, on this thread.
  private func settle() {
    guard stale else { return }
    settle(with: marks.isEmpty && chosen.isEmpty ? nil : BeatDocument(marksText))
  }

  /// `settle`, with the text already read (`doc` must be `marksText`'s).
  private func settle(with doc: BeatDocument?) {
    settleTask?.cancel(); settleTask = nil
    (marks, chosen, choiceRows) = BeatModel.settled(marks, chosen, doc)
    stale = false
  }

  /// A file renamed in the app keeps its choices and marks (the database moved them to its new path): they are the
  /// open file's from now on. (A file switched to is a different document: `documentLoaded` reads its own.)
  private func followRename() {
    guard let app, let path = app.selected?.relativePath, path != loadedDoc, let old = loadedDoc,
          !app.files.contains(where: { $0.relativePath == old }) else { return }
    loadedDoc = path
  }

  /// Writes what changed for the document the choices and marks were read for. Each is written only over what this
  /// model last read or wrote there, so it never overwrites a change made elsewhere or writes under a path the file has
  /// left. Choices are written only when their stored forms are up to date with the text (never from before an edit).
  private func save() {
    guard let doc = loadedDoc, let db = app?.db else { return }
    if !stale, choiceRows != storedChoices, db.replaceBeatChoices(choiceRows, doc: doc, ifStill: storedChoices) { storedChoices = choiceRows }
    let lines = marks.stored
    if lines != storedMarks, db.replaceStressLines(lines, doc: doc, ifStill: storedMarks) { storedMarks = lines }
  }

  // MARK: The writer's stress marks

  /// Writes all of this document's marks now (after the writer changed some).
  private func writeMarks() {
    guard let app, let f = app.selected, let db = app.db else { return }
    followRename(); save()   // a waiting meter choice first
    let lines = marks.stored
    db.replaceStressLines(lines, doc: f.relativePath, ifStill: nil)
    storedMarks = lines
    if stale { scheduleSettle() }   // what was waiting was for the marks before this change
  }

  /// What a click or a menu item does to a syllable's mark.
  enum MarkChange { case cycle, stressed, light, dictionary }

  /// Sets the writer's mark on syllable `syllable` of shown line `line` (an index into `passage.lines` and `scans`).
  /// `.cycle` goes the dictionary's reading → stressed → light → the dictionary's reading. Kept with this line (its
  /// place in the text while the document is open; in the database, its text, its neighbours now, which copy of it
  /// it is and how many copies there are), by the syllable's word and its place in the word, so it stays on that
  /// syllable under any meter. Only the mark on this syllable is replaced; marks on any other syllable (shown or not
  /// under this meter) are kept. The passage is scanned again at once, the beats fitted around the marks.
  /// A click made on a scan that is out of date (the text changed a moment ago and the panel hasn't caught up) is not
  /// taken: the panel is brought up to date instead, and the writer clicks again on what it shows then.
  func changeMark(_ change: MarkChange, line: Int, syllable: Int) {
    guard let p = passage, p.lines.indices.contains(line), scans.indices.contains(line),
          scans[line].syllables.indices.contains(syllable) else { return }
    guard let app, app.text == scannedText, choice == scannedChoice, shownChoice == scannedShown, shownRefs.indices.contains(line),
          let ref = shownRefs[line], let key = shownKeys[line], let anchor = shownAnchors[line] else { refresh(now: true); return }
    let s = scans[line], had = marks.marks(at: ref, text: key) ?? []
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
    marks.set(lineMarks, at: ref, text: key, anchor: anchor, layout: shownLayout, copies: shownCopies[line])
    marksVersion += 1
    writeMarks()
    // Note which file the marks belong to (as a meter choice does), so they follow it if it's renamed elsewhere. The
    // first line is the one the scan on show was made from (the text hasn't changed since), so the text isn't read.
    if next != nil, let f = app.selected, let db = app.db, let created = app.workspace?.created(f) {
      db.recordBeatFile(doc: f.relativePath, created: created.timeIntervalSince1970, opening: shownOpening)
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
      guard shownRefs.indices.contains(k), let ref = shownRefs[k], let key = shownKeys[k], let m = marks.marks(at: ref, text: key) else { return n }
      return n + m.count
    }
  }

  /// What the passage on show is scanned with: the writer's choice, else the suggestion's meter (plain stress when
  /// detection isn't sure). Nil before the first scan, or with no dictionary.
  var shownChoice: BeatChoice? { choice ?? suggestion?.choice }

  /// The footer's note about marks on the shown lines that this reading leaves out (`BeatChoice.hiddenMarksNote`). Only
  /// when a meter (or plain stress) is chosen or suggested and the scans on show are current: made in that reading, for
  /// this text and with the marks as they are now. So never before the first scan arrives, nor when the dictionary is
  /// missing, nor for the moment between a click and its rescan. It compares the marks those scans were made with to
  /// those they show.
  var hiddenMarksNote: String? {
    guard let shown = shownChoice, shown == scannedShown, choice == scannedChoice, let p = passage, !scans.isEmpty,
          scans.count == p.lines.count, scannedVersion == marksVersion, let app, app.text == scannedText else { return nil }
    return shown.hiddenMarksNote(kept: scannedMarkCount, shown: shownMarkCount)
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
    if suggestion != nil { suggestion = nil }
    if !plainEntries.isEmpty { plainEntries = [] }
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
    /// The meter suggested when the writer has no choice (`BeatDocument.reading`); `detected`: worked out now, not
    /// taken from the cache, so it is kept there.
    let suggestion: BeatSuggestion?
    let detected: Bool
    let plainEntries: Set<Int>
    let passage: BeatPassage?
    let scans: [LineScan]?
    let fresh: Bool
    let pins: [Int: [Int: WriterStress]]
    /// Per passage entry: its line by its place, how the writer's marks are kept with it, its stored form now and how
    /// many lines have its text; the text's layout key and first verse line; how many of the writer's marks the scan
    /// was made with, and the marks' version.
    let refs: [BeatLineRef?]
    let keys: [String?]
    let anchors: [BeatLineAnchor?]
    let copies: [Int]
    let layoutKey: String
    let opening: String
    let pinCount: Int
    let version: Int
  }

  /// Works out the section, the passage and its scan off the main thread, a moment after the last keystroke or
  /// cursor move. Only the newest request is shown. The meter shown is the writer's choice for the poem the cursor is
  /// in (`BeatChosenPoems.choices`); with none, the one suggested by detection on the poem's opening, when it is sure
  /// (`BeatDocument.reading`; plain stress when not, the call taken from `suggestions` while the opening is unchanged).
  /// Each shown line gets the writer's marks on it, under a suggested meter as under a chosen one. Nothing is stored
  /// here: a suggestion is kept in memory only.
  func refresh(now: Bool = false) {
    pending?.cancel()
    guard shown, let app, let path = app.selected?.relativePath else { clear(); return }
    followRename()
    // The choices and marks are for this text only while it is the one they were kept for, with no edit waiting.
    let tracked = path == loadedDoc && app.text == marksText && editLength == nil
    let text = app.text, sel = selection, scanner = scanner, cache = suggestions
    let chosen = tracked ? chosen : BeatChosenPoems(), marks = tracked ? marks : BeatMarkedLines()
    let version = marksVersion
    generation += 1
    let g = generation, reuse = lastKey, reused = scans
    pending = Task { [weak self] in
      if !now { try? await Task.sleep(for: .milliseconds(150)) }
      if Task.isCancelled { return }
      let work = Task.detached(priority: .userInitiated) { () -> Worked in
        let doc = BeatDocument(text)
        // The writer's choice for the poem, or detection's suggestion (detection never runs over a choice).
        let reading = doc.reading(selection: sel, choices: chosen.isEmpty ? [:] : chosen.choices(in: doc),
                                  scanner: scanner, cache: cache)
        let section = reading.section, p = reading.passage
        // The writer's marks for each shown line (by its place in the passage; each mark is placed by its word and
        // part, so its key only orders it: a later mark wins on a syllable two share).
        var pins: [Int: [Int: WriterStress]] = [:], refs: [BeatLineRef?] = [], keys: [String?] = []
        var anchors: [BeatLineAnchor?] = [], copies: [Int] = [], count = 0
        if let p {
          for k in p.lines.indices {
            let ref = doc.ref(of: p, entry: k), key = ref.flatMap { doc.key(at: $0) }
            refs.append(ref); keys.append(key); anchors.append(ref == nil ? nil : p.anchor(ofLine: k))
            copies.append(doc.copies(of: p, entry: k))
            if let ref, let key, let m = marks.marks(at: ref, text: key), !m.isEmpty {
              pins[k] = Dictionary(uniqueKeysWithValues: m.enumerated().map { ($0.offset, $0.element) })
              count += m.count
            }
          }
        }
        let layoutKey = p == nil ? "" : doc.layoutKey, opening = p == nil ? "" : doc.opening
        let worked = { (s: [LineScan]?, fresh: Bool) in
          Worked(section: section, choice: reading.choice, suggestion: reading.suggestion, detected: reading.detected,
                 plainEntries: reading.plainEntries, passage: p, scans: s, fresh: fresh, pins: pins, refs: refs,
                 keys: keys, anchors: anchors, copies: copies, layoutKey: layoutKey, opening: opening, pinCount: count,
                 version: version)
        }
        guard let p, let shownChoice = reading.shownChoice, let scanner else { return worked(nil, false) }
        if let reuse, reuse.lines == p.lines, reuse.choice == shownChoice, reuse.plain == reading.plainEntries,
           reuse.pins == pins { return worked(reused, false) }
        return worked(scanner.scan(reading, pinned: pins), true)
      }
      let w = await work.value
      guard let self else { return }
      // A call worked out now is right for its opening whether or not this refresh is still the newest: keep it.
      if w.detected, let s = w.suggestion { self.suggestions.keep(s.call, for: s.opening) }
      guard g == self.generation, !Task.isCancelled else { return }
      if self.section != w.section { self.section = w.section }
      if self.choice != w.choice { self.choice = w.choice }
      if self.suggestion?.opening != w.suggestion?.opening || self.suggestion?.call.label != w.suggestion?.call.label
          || self.suggestion?.call.reason != w.suggestion?.call.reason { self.suggestion = w.suggestion }
      if self.plainEntries != w.plainEntries { self.plainEntries = w.plainEntries }
      if self.passage != w.passage { self.passage = w.passage; if !self.pieceTargets.isEmpty { self.pieceTargets = [:] } }
      if let s = w.scans { if w.fresh { self.scans = s } } else if !self.scans.isEmpty { self.scans = [] }   // a reused scan is already on show
      let shownChoice = w.choice ?? w.suggestion?.choice
      if let p = w.passage, let shownChoice, w.scans != nil { self.lastKey = (p.lines, shownChoice, w.plainEntries, w.pins) } else { self.lastKey = nil }
      self.scannedText = text; self.scannedChoice = w.choice; self.scannedShown = shownChoice
      self.shownRefs = w.refs; self.shownKeys = w.keys; self.shownAnchors = w.anchors; self.shownCopies = w.copies
      self.shownLayout = w.layoutKey; self.shownOpening = w.opening
      self.scannedMarkCount = w.pinCount; self.scannedVersion = w.version
    }
  }
}
