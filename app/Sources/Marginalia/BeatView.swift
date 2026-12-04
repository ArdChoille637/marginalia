import AppKit
import MarginaliaKit
import SwiftUI

/// The beat view panel: a meter picker for the poem the cursor is in, then the passage with a mark over each syllable,
/// in the meter the writer chose or, with no choice, the one Marginalia suggests when it is sure (shown as its
/// suggestion, with a button to keep it; when not sure, plain stress and why). Never touches the text. A click on a
/// syllable (or its mark) sets the writer's own mark on it: the dictionary's reading → stressed → light → the
/// dictionary's reading again (DECISIONS 2026-12-04).
struct BeatView: View {
  @ObservedObject var b: BeatModel
  let theme: ThemeSpec
  let style: EditorStyle

  private var muted: Color { Color(hex: theme.muted) }
  private var rule: Color { Color(hex: theme.rule) }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      header
      Rectangle().fill(rule).frame(height: 0.5)
      content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      Rectangle().fill(rule).frame(height: 0.5)
      footer
    }
    .background(Color(hex: theme.panel))
  }

  // MARK: Picker

  private enum Pick: Hashable { case none, family(MeterFamily), common, plain }

  private var pick: Binding<Pick> {
    Binding(get: {
      switch b.choice {
      case nil: return .none
      case .plain: return .plain
      case .commonMetre: return .common
      case .meter(let m): return .family(m.family)
      }
    }, set: { p in
      switch p {
      case .none: b.choose(nil)
      case .plain: b.choose(.plain)
      case .common: b.choose(.commonMetre)
      case .family(let f):
        // Keep the beats a line already set; otherwise start from the usual count, shown and set right below.
        var n = f == .iambic ? 5 : 4
        if case .meter(let m) = b.choice, let k = m.feet.first { n = k }
        b.choose(.meter(Meter(f, feet: n)))
      }
    })
  }

  private var feet: Binding<Int> {
    Binding(get: {
      if case .meter(let m) = b.choice { return m.feet.first ?? 5 }
      return 5
    }, set: { n in
      if case .meter(let m) = b.choice { b.choose(.meter(Meter(m.family, feet: n))) }
    })
  }

  /// Whose meter this is: the poem under the nearest heading, the lines above the first heading, or the whole document.
  private var forWhat: String { b.section?.label ?? "Meter for this document" }

  private var header: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("Beats").font(.headline)
        Spacer()
        Button { b.shown = false } label: { Image(systemName: "xmark") }
          .buttonStyle(.plain).foregroundStyle(muted)
          .help("Close the beat view (⌥⌘B)")
          .accessibilityLabel("Close the beat view")
      }
      Text(forWhat).font(.system(size: 11)).foregroundStyle(muted).lineLimit(2)
      Picker(forWhat, selection: pick) {
        Text("Choose the meter…").tag(Pick.none)
        Divider()
        ForEach(MeterFamily.allCases, id: \.self) { Text($0.rawValue.capitalized).tag(Pick.family($0)) }
        Divider()
        Text("Common metre (4 beats, then 3)").tag(Pick.common)
        Text("Plain stress (free verse)").tag(Pick.plain)
      }
      .labelsHidden()
      .pickerStyle(.menu)
      .help("The meter this poem is written in. Until you choose, Marginalia suggests one only when it is sure; your choice always wins.")
      if case .meter(let m) = b.choice {
        Stepper(value: feet, in: BeatChoice.footRange) {
          let n = m.feet.first ?? 0
          Text("\(n) beat\(n == 1 ? "" : "s") a line (\(BeatChoice.footName(n)))")
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 10)
  }

  // MARK: Lines

  @ViewBuilder private var content: some View {
    switch b.dictionary {
    case .missing(let why):
      message("Marginalia can't open its pronouncing dictionary, so it can't mark beats.\n\n\(why)")
    case .notLoaded, .loading:
      HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Opening the pronouncing dictionary…") }
        .font(.callout).foregroundStyle(muted).padding(14)
    case .ready:
      if let p = b.passage, b.shownChoice != nil, b.scans.count == p.lines.count {
        VStack(alignment: .leading, spacing: 0) {
          if b.choice == nil, let s = b.suggestion { suggestionNote(s) }
          lines(p)
        }
      } else if b.passage != nil && b.choice == nil && b.suggestion == nil {
        // The first scan hasn't come back yet (or the poem has no lines to read).
        message("Choose the meter this poem is written in, above.\n\nWriting free verse? Choose Plain stress to see each word's own stress, with no beats.")
      } else if b.passage == nil {
        message("Put the cursor in a stanza, or select the lines you want marked.")
      } else {
        Color.clear
      }
    }
  }

  /// What Marginalia suggests when the writer hasn't chosen a meter: the meter it thinks the poem is in, marked as its
  /// suggestion, with a button to keep it as the writer's own; or, when it isn't sure, that it shows plain stress, why,
  /// and that the writer picks. The suggestion itself is never stored.
  private func suggestionNote(_ s: BeatSuggestion) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(s.note).font(.callout).fixedSize(horizontal: false, vertical: true)
      Text("Why: \(s.why)").font(.system(size: 11)).foregroundStyle(muted).fixedSize(horizontal: false, vertical: true)
      if s.sure, let name = s.meterName {
        Button { b.keepSuggestion() } label: {
          Text("Use this meter").underline().foregroundStyle(Color(hex: theme.mark))
        }
        .buttonStyle(.plain).font(.system(size: 11))
        .help("Keep \(name) as your own choice for this poem.")
        .accessibilityHint("Keeps \(name) as your choice for this poem.")
      }
    }
    .textSelection(.enabled)
    .padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 4)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .contain)
  }

  private func message(_ s: String) -> some View {
    Text(s).font(.callout).foregroundStyle(muted).padding(14).fixedSize(horizontal: false, vertical: true)
      .textSelection(.enabled)
  }

  private func lines(_ p: BeatPassage) -> some View {
    // What the lines are scanned with: the writer's choice, or the suggestion's (plain stress when it isn't sure).
    let metred = b.shownChoice != .plain
    let common = b.shownChoice == .commonMetre
    let font = NSFont(descriptor: style.font.fontDescriptor, size: 15) ?? NSFont.systemFont(ofSize: 15)
    // The row to scroll to, and the document line it shows: moving to another stanza scrolls even when the cursor is
    // at the same place in it. Rows are known to the scroll view by their place in the list (the ForEach's id),
    // never by document line number (a line broken with <br> gives several rows).
    let target = p.caretLine.map { ScrollTarget(row: $0, line: p.lineNumbers[$0]) }
    return ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 6) {
          ForEach(p.lines.indices, id: \.self) { i in
            let s = b.scans[i]
            if s.stanzaBreak || s.words.isEmpty {
              Spacer().frame(height: 10)
            } else {
              // A title line the suggestion set aside is scanned with plain stress: no beats, no caption.
              let titled = b.plainEntries.contains(i)
              BeatLineView(scan: s, caret: i == p.caretLine, metred: metred && !titled,
                           caption: common && !titled ? s.lineInStanza.map { $0 % 2 == 1 ? "4 beats" : "3 beats" } : nil,
                           theme: theme, font: font,
                           onMark: { syllable, change in b.changeMark(change, line: i, syllable: syllable) },
                           target: b.pieceTargets[i] ?? [:],
                           onTarget: { piece, k in b.pieceTargets[i, default: [:]][piece] = k })
            }
          }
        }
        .padding(.horizontal, 8).padding(.vertical, 10)
      }
      .onChange(of: target, initial: true) { _, t in
        // Also when the list first appears (panel opened, meter first chosen, document switched).
        guard let t else { return }
        DispatchQueue.main.async { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(t.row, anchor: .center) } }
      }
    }
  }

  // MARK: Footer

  private var footer: some View {
    VStack(alignment: .leading, spacing: 3) {
      if let p = b.passage, b.shownChoice != nil {
        Text((p.scope == .stanza ? "The stanza at the cursor" : "The lines you selected") + " · \(p.countText)")
      }
      if b.shownChoice != nil {
        Text(b.shownChoice == .plain
             ? "/ stressed   x light   ? not in the dictionary"
             : "/ stressed   x light   ? not in the dictionary   coloured: on a beat")
        Text("underlined: a mark you set (click a syllable: stressed, then light, then the dictionary's again)")
      }
      if b.keptMarkCount > 0, let p = b.passage {
        Button { b.clearShownMarks() } label: {
          Text(p.scope == .stanza ? "Clear my marks in this stanza" : "Clear my marks in these lines")
            .underline().foregroundStyle(Color(hex: theme.mark))
        }
        .buttonStyle(.plain).font(.system(size: 11)).padding(.top, 2)
        .help("Forget the stresses you set on the lines shown here; the dictionary's readings come back. The same line elsewhere keeps its own.")
        if let note = b.hiddenMarksNote {
          Text(note).fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .font(.system(size: 11)).foregroundStyle(muted)
    .padding(.horizontal, 14).padding(.vertical, 6)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// One line: its words, a mark over each syllable, then what the scan noticed, in plain words. Each marked piece is a
/// button: a click (or Space when it has keyboard focus) steps the writer's own mark on its syllable through stressed,
/// light and the dictionary's reading; its context menu sets one directly (also the keys S, L and D when focused). A
/// mark the writer set is underlined, and VoiceOver calls it "your mark". A piece over more than one syllable (a letter
/// said as several, like w) acts on one of them at a time, the one whose mark is shaded: the left and right arrow keys
/// move between them, and VoiceOver has actions named for each ("Mark syllable 2 stressed").
struct BeatLineView: View {
  let scan: LineScan
  let caret: Bool
  let metred: Bool
  let caption: String?
  let theme: ThemeSpec
  let font: NSFont
  /// The writer changed the mark on a syllable (an index into `scan.syllables`).
  var onMark: (Int, BeatModel.MarkChange) -> Void = { _, _ in }
  /// For a piece over more than one syllable (by its first syllable): which of them a click or a key acts on (0 when
  /// not given). Kept by the panel's model (`BeatModel.pieceTargets`), not here: the line view holds no state of its own.
  var target: [Int: Int] = [:]
  /// The writer chose another of a piece's syllables (the piece's first syllable, the place of the one chosen in it).
  var onTarget: (Int, Int) -> Void = { _, _ in }

  var body: some View {
    let muted = Color(hex: theme.muted)
    let pieces = BeatLineView.pieces(scan)
    VStack(alignment: .leading, spacing: 3) {
      HStack(alignment: .firstTextBaseline) {
        FlowLayout(spacing: (" " as NSString).size(withAttributes: [.font: font]).width, lineSpacing: 4) {
          ForEach(pieces.indices, id: \.self) { i in piece(pieces[i]).layoutValue(key: StartsWord.self, value: pieces[i].startsWord) }
        }
        if let caption {
          Spacer(minLength: 4)
          Text(caption).font(.system(size: 10)).foregroundStyle(muted).accessibilityHidden(true)
        }
      }
      ForEach(scan.plainDeviations, id: \.self) { d in
        Text(d).font(.system(size: 11)).foregroundStyle(muted).fixedSize(horizontal: false, vertical: true)
          .textSelection(.enabled).accessibilityHidden(true)   // read out with the line, below
      }
    }
    .padding(.leading, 9).padding(.trailing, 6).padding(.vertical, 4)
    .frame(maxWidth: .infinity, alignment: .leading)
    // The cursor's line: a bar at the side, so nothing sits behind the marks (contrast stays as on the panel).
    .overlay(alignment: .leading) {
      if caret { RoundedRectangle(cornerRadius: 1).fill(Color(hex: theme.mark)).frame(width: 2.5).padding(.vertical, 2) }
    }
    // The line is read as a whole (its summary), and each syllable piece inside it is a button of its own.
    .accessibilityElement(children: .contain)
    .accessibilityLabel(BeatLineView.spoken(scan, pieces: pieces, metred: metred, caption: caption, caret: caret))
  }

  private func label(_ p: Piece, target: Int?) -> some View {
    Text(p.text).font(Font(font as CTFont)).foregroundStyle(Color(hex: theme.ink))
      .padding(.top, 15)
      .overlay(alignment: .top) {
        if !p.marks.isEmpty {
          // One mark per syllable; the writer's own are underlined.
          Text(BeatLineView.markText(p, target: target, shade: Color(hex: theme.mark).opacity(0.22)))
            .font(.system(size: 11, weight: p.onBeat ? .bold : .regular, design: .monospaced))
            .foregroundStyle(color(p)).fixedSize()
        }
      }
  }

  /// The marks over a piece, one per syllable, the writer's own underlined; with `target`, that syllable's mark shaded
  /// (the one a click or a key acts on, in a piece over more than one syllable).
  static func markText(_ p: Piece, target: Int? = nil, shade: Color = .clear) -> AttributedString {
    var out = AttributedString()
    for (k, c) in p.marks.enumerated() {
      var m = AttributedString(String(c))
      if p.writer.indices.contains(k) && p.writer[k] { m.underlineStyle = .single }
      if k == target { m.backgroundColor = shade }
      out += m
    }
    return out
  }

  /// Which of a piece's syllables a click or a key acts on (0 for a piece over one syllable).
  private func targetIndex(_ p: Piece) -> Int {
    guard let f = p.syllables.first else { return 0 }
    return min(max(target[f] ?? 0, 0), max(p.syllables.count - 1, 0))
  }

  @ViewBuilder private func piece(_ p: Piece) -> some View {
    if !p.syllables.isEmpty {
      let many = p.syllables.count > 1
      let k = targetIndex(p), si = p.syllables[k], f = p.syllables[0]
      Button { onMark(si, .cycle) } label: { label(p, target: many ? k : nil).contentShape(Rectangle()) }
        .buttonStyle(.plain)
        .contextMenu { menu(p) }
        .onKeyPress(characters: CharacterSet(charactersIn: "sldSLD")) { press in
          switch press.characters.lowercased() {
          case "s": onMark(si, .stressed)
          case "l": onMark(si, .light)
          default: onMark(si, .dictionary)
          }
          return .handled
        }
        .onKeyPress(.leftArrow) {
          guard many else { return .ignored }
          onTarget(f, max(0, k - 1)); return .handled
        }
        .onKeyPress(.rightArrow) {
          guard many else { return .ignored }
          onTarget(f, min(p.syllables.count - 1, k + 1)); return .handled
        }
        .help(BeatLineView.helpText(p, target: k))
        .accessibilityLabel(BeatLineView.pieceLabel(p, scan: scan, metred: metred, target: many ? k : nil))
        .accessibilityHint(many
                           ? "Changes your mark on syllable \(k + 1). Each syllable also has its own actions; the left and right arrow keys choose the syllable."
                           : "Changes your mark: stressed, light, or the dictionary's reading.")
        .accessibilityAction(named: "Mark stressed") { onMark(si, .stressed) }
        .accessibilityAction(named: "Mark light") { onMark(si, .light) }
        .accessibilityAction(named: "Use the dictionary's reading") { onMark(si, .dictionary) }
        .accessibilityActions {
          if many {
            ForEach(Array(p.syllables.enumerated()), id: \.offset) { n, s in
              Button("Mark syllable \(n + 1) stressed") { onMark(s, .stressed) }
              Button("Mark syllable \(n + 1) light") { onMark(s, .light) }
              Button("Syllable \(n + 1): use the dictionary's reading") { onMark(s, .dictionary) }
            }
          }
        }
    } else {
      label(p, target: nil).accessibilityHidden(true)   // punctuation, a clitic printed apart: no syllable to mark
    }
  }

  /// The tooltip over a piece.
  static func helpText(_ p: Piece, target k: Int) -> String {
    if p.syllables.count > 1 {
      return "This holds \(p.syllables.count) syllables. A click changes your mark on syllable \(k + 1) (its mark is shaded); "
        + "with keyboard focus, the left and right arrow keys choose another. Control-click for a menu with all of them."
    }
    return p.writer.contains(true)
      ? "Your mark. Click to change it (stressed, light, the dictionary's reading); Control-click for a menu."
      : "Click to set your own mark here (stressed, then light, then the dictionary's reading again); Control-click for a menu."
  }

  /// The context menu: set the mark directly. A piece holding two syllables gets a set of items for each.
  @ViewBuilder private func menu(_ p: Piece) -> some View {
    ForEach(Array(p.syllables.enumerated()), id: \.offset) { k, si in
      if p.syllables.count > 1 { Text("Syllable \(k + 1) of \u{201C}\(p.text)\u{201D}") }
      Button("Mark stressed") { onMark(si, .stressed) }
      Button("Mark light") { onMark(si, .light) }
      Button("Use the dictionary's reading") { onMark(si, .dictionary) }.disabled(!scan.syllables[si].writerMark)
      if k + 1 < p.syllables.count { Divider() }
    }
  }

  private func color(_ p: Piece) -> Color {
    if p.marks.contains("?") { return Color(hex: theme.muted) }
    if metred { return Color(hex: p.onBeat ? theme.mark : theme.muted) }
    return Color(hex: p.marks.contains("/") ? theme.ink : theme.muted)
  }

  // MARK: Placing marks

  struct Piece: Equatable {
    let text: String
    let marks: String
    let onBeat: Bool
    /// First piece of a word (a space goes before it, and a row may break before it).
    let startsWord: Bool
    /// The syllables whose marks sit over this piece (indexes into `LineScan.syllables`), in mark order.
    var syllables: [Int] = []
    /// Per mark: the writer set it.
    var writer: [Bool] = []
  }

  /// The line cut into words (at spaces), each word into the pieces its syllables' marks sit over
  /// (`LineScan.characterRange(ofSyllable:)`). Punctuation and clitics get no mark.
  static func pieces(_ s: LineScan) -> [Piece] {
    let chars = Array(s.line)
    // Which syllable(s) own each character. Ranges that overlap share one piece, marks in order.
    var owner = [Int?](repeating: nil, count: chars.count)
    var groups: [[Int]] = []
    let ranges = s.syllables.indices.map { s.characterRange(ofSyllable: $0) }
    for i in s.syllables.indices.sorted(by: { ranges[$0].lowerBound < ranges[$1].lowerBound }) {
      let r = ranges[i].clamped(to: 0..<chars.count)
      if let g = r.compactMap({ owner[$0] }).first {
        groups[g].append(i)
        for c in r { owner[c] = g }
      } else {
        groups.append([i])
        for c in r { owner[c] = groups.count - 1 }
      }
    }
    var out: [Piece] = []
    var text = "", current: Int? = nil, wordStart = true
    func closePiece() {
      guard !text.isEmpty else { return }
      let syls = current.map { groups[$0] } ?? []
      let marks = syls.map { String(s.syllables[$0].mark) }.joined()
      let onBeat = syls.contains { s.syllables[$0].beat == true }
      out.append(Piece(text: text, marks: marks, onBeat: onBeat, startsWord: wordStart, syllables: syls,
                       writer: syls.map { s.syllables[$0].writerMark }))
      text = ""; wordStart = false
    }
    for (k, c) in chars.enumerated() {
      if c.isWhitespace { closePiece(); current = nil; wordStart = true; continue }
      if !text.isEmpty && current != owner[k] { closePiece() }
      if text.isEmpty { current = owner[k] }
      text.append(c)
    }
    closePiece()
    return out
  }

  /// What VoiceOver reads for one piece: its text, its mark in words, whether that's on a beat, and "your mark" for a
  /// mark the writer set (e.g. "gar: stressed, your mark, on a beat").
  /// A piece over more than one syllable says which one its keys and plain actions change (`target`).
  static func pieceLabel(_ p: Piece, scan: LineScan, metred: Bool, target: Int? = nil) -> String {
    let words = p.syllables.map { si -> String in
      let s = scan.syllables[si]
      var w = s.mark == "/" ? "stressed" : s.mark == "x" ? "light" : "not in the dictionary"
      if s.writerMark { w += ", your mark" }
      if metred && s.beat == true { w += ", on a beat" }
      return w
    }
    let said = "\(p.text): " + words.joined(separator: "; then ")
    guard let target, p.syllables.count > 1 else { return said }
    return said + ". \(p.syllables.count) syllables; syllable \(target + 1) is the one a click changes"
  }

  /// What VoiceOver reads for a line: the line, how many beats it should have, where the beats fall, stresses off the
  /// beat, beats on light syllables, words not in the dictionary, then the notes (the writer's own marks first: "You
  /// marked gar (in garden) as stressed.").
  static func spoken(_ s: LineScan, pieces: [Piece], metred: Bool, caption: String?, caret: Bool) -> String {
    var parts: [String] = [s.line]
    if caret { parts.append("The cursor's line.") }
    if let caption { parts.append("Should have \(caption).") }
    func list(_ ps: [Piece]) -> String { ps.map(\.text).joined(separator: ", ") }
    let unknown = pieces.filter { $0.marks.contains("?") }
    let known = pieces.filter { !$0.marks.isEmpty && !$0.marks.contains("?") }
    if metred {
      let beats = known.filter(\.onBeat)
      let offStress = known.filter { !$0.onBeat && $0.marks.contains("/") }
      let lightBeat = known.filter { $0.onBeat && !$0.marks.contains("/") }
      if !beats.isEmpty { parts.append("Beats on: \(list(beats)).") }
      if !offStress.isEmpty { parts.append("Stressed off the beat: \(list(offStress)).") }
      if !lightBeat.isEmpty { parts.append("Light syllable on a beat: \(list(lightBeat)).") }
    } else {
      let stressed = known.filter { $0.marks.contains("/") }
      if !stressed.isEmpty { parts.append("Stressed: \(list(stressed)).") }
    }
    if !unknown.isEmpty { parts.append("Not in the dictionary: \(list(unknown)).") }
    parts.append(contentsOf: s.plainDeviations)
    return parts.joined(separator: " ")
  }
}

/// Marks a flow item as the first piece of a word.
struct StartsWord: LayoutValueKey { static let defaultValue = true }

/// Lays out word pieces left to right, wrapping onto a new row when the width runs out. A space goes before each word;
/// rows break between words, and inside a word only when the word alone is wider than the row. A single piece wider
/// than the row is given the row's width (its text wraps).
struct FlowLayout: Layout {
  var spacing: CGFloat = 4
  var lineSpacing: CGFloat = 2

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? .infinity
    let rows = arrange(subviews, width: width)
    let used = rows.map(\.width).max() ?? 0
    let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, rows.count - 1))
    return CGSize(width: width.isFinite ? min(used, width) : used, height: height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var y = bounds.minY
    for row in arrange(subviews, width: bounds.width) {
      for item in row.items {
        subviews[item.index].place(at: CGPoint(x: bounds.minX + item.x, y: y + row.height - item.size.height),
                                   proposal: item.proposal)
      }
      y += row.height + lineSpacing
    }
  }

  private struct Item { let index: Int; var x: CGFloat; let size: CGSize; let proposal: ProposedViewSize }
  private struct Row { var items: [Item] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

  private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
    // Group pieces into words.
    var words: [[Int]] = []
    for i in subviews.indices {
      if subviews[i][StartsWord.self] || words.isEmpty { words.append([i]) } else { words[words.count - 1].append(i) }
    }
    var rows: [Row] = [], row = Row()
    func newRow() { if !row.items.isEmpty { rows.append(row) }; row = Row() }
    func add(_ i: Int, gap: CGFloat) {
      var proposal = ProposedViewSize.unspecified
      var size = subviews[i].sizeThatFits(.unspecified)
      if size.width > width && width.isFinite {   // one piece wider than the row: let its text wrap
        proposal = ProposedViewSize(width: width, height: nil)
        size = subviews[i].sizeThatFits(proposal)
      }
      let x = row.items.isEmpty ? 0 : row.width + gap
      row.items.append(Item(index: i, x: x, size: size, proposal: proposal))
      row.width = x + size.width
      row.height = max(row.height, size.height)
    }
    for word in words {
      let sizes = word.map { subviews[$0].sizeThatFits(.unspecified) }
      let wordWidth = sizes.map(\.width).reduce(0, +)
      if !row.items.isEmpty && row.width + spacing + wordWidth > width { newRow() }
      for (k, i) in word.enumerated() {
        if k > 0 && !row.items.isEmpty && row.width + sizes[k].width > width && wordWidth > width { newRow() }
        add(i, gap: k == 0 ? spacing : 0)
      }
    }
    newRow()
    return rows
  }
}

/// Where the beat list scrolls: a row of the list, and the document line it shows.
struct ScrollTarget: Equatable { let row: Int; let line: Int }
