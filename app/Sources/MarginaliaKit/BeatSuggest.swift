import Foundation

// Beat view: the meter the app suggests when the writer hasn't chosen one (DECISIONS 2026-12-04, "Only when
// confident"; research/27). Detection runs only for a poem with no choice of the writer's, reads the poem's opening (its
// first lines, not the window on show, so the suggestion holds still while the writer scrolls), and names a meter only
// when `MeterScanner.detectPassage` is sure; otherwise the panel shows plain stress and why. The writer's own choice
// always wins: a poem with one is never detected. Nothing here is stored, anywhere: a suggestion lives in memory only,
// is worked out again from the text, and is never written to `beat_choice` or to preferences (docs/ENCRYPTION-READY.md).

/// The opening of a poem as meter detection reads it: its first `maxLines` verse lines, in order, with "" for each run
/// of lines that ends a stanza between them (blank lines, a thematic break, a code fence); comments left out. The
/// lines are as the beat view shows them (`BeatPassage.lines`), so markup is taken off.
public struct BeatOpening: Sendable, Equatable {
  /// The lines handed to detection. Also the key a call is kept by (`BeatSuggestionCache`).
  public let lines: [String]
  /// Per entry: the row it is in the document it was read from (-1 for a stanza break). Good only for that text.
  let rows: [Int]
  /// research/25 bar (g) caps a scan at 40 lines; detection reads no more.
  public static let maxLines = BeatPassage.maxLines

  public init(lines: [String]) { self.lines = lines; rows = [Int](repeating: -1, count: lines.count) }
  init(lines: [String], rows: [Int]) { self.lines = lines; self.rows = rows }
}

/// The meter the beat view suggests for a poem the writer hasn't chosen one for: detection's call on the poem's opening.
/// Never stored.
public struct BeatSuggestion: Sendable {
  /// The lines detection read.
  public let opening: [String]
  public let call: PassageMeterCall
  public init(opening: [String], call: PassageMeterCall) { self.opening = opening; self.call = call }

  /// What the passage is scanned with: the meter named when detection is sure, plain stress when it isn't.
  public var choice: BeatChoice { call.choice }
  public var sure: Bool { call.sure }

  /// The meter named, in words: "iambic tetrameter (4 beats a line)", "common metre (4 beats, then 3)". Nil when not sure.
  public var meterName: String? {
    guard call.sure else { return nil }
    switch call.choice {
    case .commonMetre: return "common metre (4 beats, then 3)"
    case .meter(let m):
      let n = m.feet.first ?? 0
      return "\(m.family.rawValue) \(BeatChoice.footName(n)) (\(n) beat\(n == 1 ? "" : "s") a line)"
    case .plain: return nil
    }
  }

  /// The panel's note, in plain words. Sure: what Marginalia thinks, and that it is a suggestion the writer can change.
  /// Not sure: that it shows plain stress, and that the writer picks.
  public var note: String {
    if let name = meterName {
      return "Marginalia thinks this poem is in \(name). This is its suggestion, not your choice. Choose a meter above to change it."
    }
    return "Marginalia isn't sure of this poem's meter, so it shows each word's own stress, with no beats. You pick: choose a meter above to see beats."
  }

  /// Why, in plain words (detection's reason). Shown under the note.
  public var why: String { call.reason }
}

/// Detection calls by the opening they were made on, kept in memory only, so a poem is detected again only when its
/// opening changes: typing further down, or moving the cursor, doesn't run detection. Holds the last `capacity`
/// openings (then starts again). Never stored.
public struct BeatSuggestionCache: Sendable {
  private var calls: [[String]: PassageMeterCall] = [:]
  public static let capacity = 16
  public init() {}
  public func call(for opening: [String]) -> PassageMeterCall? { calls[opening] }
  public mutating func keep(_ call: PassageMeterCall, for opening: [String]) {
    if calls[opening] == nil && calls.count >= Self.capacity { calls = [:] }
    calls[opening] = call
  }
  public var count: Int { calls.count }
  public mutating func removeAll() { calls = [:] }
}

/// What the beat view shows for a cursor or selection, before scanning: the poem, the writer's choice for it, the
/// suggestion when there is no choice, and the passage. `MeterScanner.scan(_:pinned:)` scans it.
public struct BeatReading: Sendable {
  public let section: BeatSection
  /// The writer's own choice for the poem; nil when they haven't made one.
  public let choice: BeatChoice?
  /// Detection's call on the poem's opening. Only when the writer has no choice (and the dictionary is loaded).
  public let suggestion: BeatSuggestion?
  /// The lines on show; nil when the cursor isn't in a stanza.
  public let passage: BeatPassage?
  /// Entries of `passage` scanned with plain stress under a sure suggestion: a title line detection set aside
  /// (`PassageMeterCall.headingLines`).
  public let plainEntries: Set<Int>
  /// Detection ran for this reading (the call wasn't in the cache).
  public let detected: Bool

  /// What the passage is scanned with: the writer's choice, else the suggestion's (plain stress when not sure).
  public var shownChoice: BeatChoice? { choice ?? suggestion?.choice }
}

extension BeatDocument {
  /// The opening of the poem with key `key` (`BeatSection.key`): see `BeatOpening`. Empty when there's no such poem
  /// or it has no verse.
  public func opening(ofPoem key: String) -> BeatOpening {
    guard let si = sectionIndex(key: key) else { return BeatOpening(lines: [], rows: []) }
    var lines: [String] = [], rows: [Int] = [], verse = 0, started = false
    scan: for r in doc.kinds.indices {
      guard doc.rowSection[r] == si else { if started { break scan } else { continue } }
      started = true
      switch doc.kinds[r] {
      case .hidden: continue
      case .break:
        if let l = lines.last, !l.isEmpty { lines.append(""); rows.append(-1) }
      case .verse:
        if verse == BeatOpening.maxLines { break scan }
        lines.append(doc.rowText[r]); rows.append(r); verse += 1
      }
    }
    while lines.last == "" { lines.removeLast(); rows.removeLast() }
    return BeatOpening(lines: lines, rows: rows)
  }

  /// The row of a passage entry in this document (nil for a stanza break, or an entry that isn't verse here).
  func row(of p: BeatPassage, entry k: Int) -> Int? { ref(of: p, entry: k).flatMap { row(of: $0) } }

  /// What the beat view shows for `selection`. `choices`: the writer's choices by section key (`BeatChosenPoems.choices`).
  /// With no choice for the poem and a scanner (the dictionary loaded), the poem's opening is detected
  /// (`MeterScanner.detectPassage`), or its call taken from `cache` when the opening is unchanged; a new call is in
  /// `suggestion` and `detected` is set, for the caller to keep in its cache. With a choice, detection never runs.
  /// Stores nothing.
  public func reading(selection: NSRange, choices: [String: BeatChoice], scanner: MeterScanner?,
                      cache: BeatSuggestionCache) -> BeatReading {
    let section = section(for: selection)
    let choice = choices[section.key]
    var suggestion: BeatSuggestion?, detected = false
    var opening = BeatOpening(lines: [], rows: [])
    if choice == nil, let scanner {
      opening = self.opening(ofPoem: section.key)
      if !opening.lines.isEmpty {
        if let known = cache.call(for: opening.lines) {
          suggestion = BeatSuggestion(opening: opening.lines, call: known)
        } else {
          suggestion = BeatSuggestion(opening: opening.lines, call: scanner.detectPassage(opening.lines))
          detected = true
        }
      }
    }
    let shown = choice ?? suggestion?.choice
    let p = passage(selection: selection, commonMetre: shown == .commonMetre)
    var plain = Set<Int>()
    if let p, let s = suggestion, s.sure, !s.call.headingLines.isEmpty {
      let headingRows = Set(s.call.headingLines.compactMap { opening.rows.indices.contains($0) ? opening.rows[$0] : nil }
        .filter { $0 >= 0 })
      for k in p.lines.indices { if let r = row(of: p, entry: k), headingRows.contains(r) { plain.insert(k) } }
    }
    return BeatReading(section: section, choice: choice, suggestion: suggestion, passage: p, plainEntries: plain,
                       detected: detected)
  }
}

extension MeterScanner {
  /// Scans a reading's passage with its shown choice (the writer's, or the suggestion's), the writer's marks kept
  /// (`pinned` as in `scanPassage(_:choice:pinned:)`): under a suggested meter exactly as under the same meter chosen.
  /// A title line detection set aside (`BeatReading.plainEntries`) is scanned with plain stress, its marks kept, as
  /// `detectAndScanPassage` does. Nil when there is no passage or nothing to scan with.
  public func scan(_ r: BeatReading, pinned: [Int: [Int: WriterStress]]) -> [LineScan]? {
    guard let p = r.passage, let choice = r.shownChoice else { return nil }
    var scans = scanPassage(p.lines, choice: choice, pinned: pinned)
    for k in r.plainEntries where scans.indices.contains(k) {
      var ls = plainBeats(p.lines[k], pinned: pinned[k] ?? [:])
      ls.stanza = scans[k].stanza
      ls.lineInStanza = scans[k].lineInStanza
      scans[k] = ls
    }
    return scans
  }
}
