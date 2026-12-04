import AppKit
import MarginaliaKit
import SwiftUI

/// The beat view (Phase D; DECISIONS 2026-12-03). The writer picks the meter for each poem (the section under a heading,
/// or the whole document when it has none); the app then marks each syllable of the stanza at the cursor, or of the
/// selected lines, in that meter. It never names a meter on its own and never touches the text: it reads the document
/// and the cursor, nothing else.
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
  /// The section the cursor is in ("" = the document has no heading above it). Nil until first worked out.
  @Published private(set) var section: String?
  /// The writer's choice for that section; nil until they make one (then nothing is scanned).
  @Published private(set) var choice: BeatChoice?
  /// What's on show: the passage and one scan per line ("" lines come back as stanza breaks).
  @Published private(set) var passage: BeatPassage?
  @Published private(set) var scans: [LineScan] = []
  @Published private(set) var dictionary: DictionaryState = .notLoaded

  private weak var app: AppModel?
  private var selection = NSRange(location: 0, length: 0)
  /// This document's choices by section, kept in the folder's database (they follow a renamed file).
  private var choices: [String: BeatChoice] = [:]
  private var scanner: MeterScanner?
  private var pending: Task<Void, Never>?
  private var generation = 0
  /// The last scan's input, so moving the cursor inside the same stanza doesn't scan it again.
  private var lastKey: (lines: [String], choice: BeatChoice)?

  init(app: AppModel) {
    self.app = app
    shown = UserDefaults.standard.bool(forKey: Pref.beats)
    choices = loadChoices()
    if shown { loadDictionary() }
  }

  // MARK: Events from the window

  func documentLoaded() {
    choices = loadChoices()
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

  /// The writer's choice for the section the cursor is in. The section is worked out here and now, not taken from the
  /// last refresh, which can lag a cursor move by a moment (a choice must never land on the poem just left).
  func choose(_ c: BeatChoice?) {
    let s = app.map { BeatDocument($0.text).section(at: selection.location) } ?? section ?? ""
    if section != s { section = s }
    choices[s] = c
    if let doc = app?.selected?.relativePath { app?.db?.setBeatChoice(c?.storageKey, doc: doc, section: s) }
    if choice != c { choice = c }
    refresh(now: true)
  }

  private func loadChoices() -> [String: BeatChoice] {
    guard let doc = app?.selected?.relativePath, let stored = app?.db?.beatChoices(doc: doc) else { return [:] }
    return stored.compactMapValues { BeatChoice(storageKey: $0) }
  }

  private func clear() {
    if passage != nil { passage = nil }
    if !scans.isEmpty { scans = [] }
    lastKey = nil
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
    let text = app.text, sel = selection, choices = choices, scanner = scanner
    generation += 1
    let g = generation, reuse = lastKey, reused = scans
    pending = Task { [weak self] in
      if !now { try? await Task.sleep(for: .milliseconds(150)) }
      if Task.isCancelled { return }
      let work = Task.detached(priority: .userInitiated) { () -> (String, BeatChoice?, BeatPassage?, [LineScan]?, Bool) in
        let doc = BeatDocument(text)
        let section = doc.section(at: sel.location)
        let choice = choices[section]
        let p = doc.passage(selection: sel, commonMetre: choice == .commonMetre)
        guard let p, let choice, let scanner else { return (section, choice, p, nil, false) }
        if let reuse, reuse.lines == p.lines, reuse.choice == choice { return (section, choice, p, reused, false) }
        return (section, choice, p, scanner.scanPassage(p.lines, choice: choice), true)
      }
      let (section, choice, p, s, fresh) = await work.value
      guard let self, g == self.generation, !Task.isCancelled else { return }
      if self.section != section { self.section = section }
      if self.choice != choice { self.choice = choice }
      if self.passage != p { self.passage = p }
      if let s { if fresh { self.scans = s } } else if !self.scans.isEmpty { self.scans = [] }   // a reused scan is already on show
      if let p, let choice, s != nil { self.lastKey = (p.lines, choice) } else { self.lastKey = nil }
    }
  }
}
