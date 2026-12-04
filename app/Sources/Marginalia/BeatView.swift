import AppKit
import MarginaliaKit
import SwiftUI

/// The beat view panel: a meter picker for the poem the cursor is in, then the passage with a mark over each syllable.
/// Read-only.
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
      .help("The meter this poem is written in. Marginalia marks beats only in the meter you choose; it never guesses one.")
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
      if b.passage != nil && b.choice == nil {
        message("Choose the meter this poem is written in, above. Beats show only after you choose: Marginalia doesn't guess the meter.\n\nWriting free verse? Choose Plain stress to see each word's own stress, with no beats.")
      } else if let p = b.passage, b.scans.count == p.lines.count {
        lines(p)
      } else if b.passage == nil {
        message("Put the cursor in a stanza, or select the lines you want marked.")
      } else {
        Color.clear
      }
    }
  }

  private func message(_ s: String) -> some View {
    Text(s).font(.callout).foregroundStyle(muted).padding(14).fixedSize(horizontal: false, vertical: true)
      .textSelection(.enabled)
  }

  private func lines(_ p: BeatPassage) -> some View {
    let metred = b.choice != .plain
    let common = b.choice == .commonMetre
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
              BeatLineView(scan: s, caret: i == p.caretLine, metred: metred,
                           caption: common ? s.lineInStanza.map { $0 % 2 == 1 ? "4 beats" : "3 beats" } : nil,
                           theme: theme, font: font)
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
      if let p = b.passage, b.choice != nil {
        Text((p.scope == .stanza ? "The stanza at the cursor" : "The lines you selected") + " · \(p.countText)")
      }
      if b.choice != nil {
        Text(b.choice == .plain
             ? "/ stressed   x light   ? not in the dictionary"
             : "/ stressed   x light   ? not in the dictionary   coloured: on a beat")
      }
    }
    .font(.system(size: 11)).foregroundStyle(muted)
    .padding(.horizontal, 14).padding(.vertical, 6)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// One line: its words, a mark over each syllable, then what the scan noticed, in plain words.
struct BeatLineView: View {
  let scan: LineScan
  let caret: Bool
  let metred: Bool
  let caption: String?
  let theme: ThemeSpec
  let font: NSFont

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
          Text(caption).font(.system(size: 10)).foregroundStyle(muted)
        }
      }
      ForEach(scan.plainDeviations, id: \.self) { d in
        Text(d).font(.system(size: 11)).foregroundStyle(muted).fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.leading, 9).padding(.trailing, 6).padding(.vertical, 4)
    .frame(maxWidth: .infinity, alignment: .leading)
    // The cursor's line: a bar at the side, so nothing sits behind the marks (contrast stays as on the panel).
    .overlay(alignment: .leading) {
      if caret { RoundedRectangle(cornerRadius: 1).fill(Color(hex: theme.mark)).frame(width: 2.5).padding(.vertical, 2) }
    }
    .textSelection(.enabled)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(BeatLineView.spoken(scan, pieces: pieces, metred: metred, caption: caption, caret: caret))
  }

  private func piece(_ p: Piece) -> some View {
    Text(p.text).font(Font(font as CTFont)).foregroundStyle(Color(hex: theme.ink))
      .padding(.top, 15)
      .overlay(alignment: .top) {
        if !p.marks.isEmpty {
          Text(p.marks).font(.system(size: 11, weight: p.onBeat ? .bold : .regular, design: .monospaced))
            .foregroundStyle(color(p)).fixedSize()
        }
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
      let marks = current.map { groups[$0].map { String(s.syllables[$0].mark) }.joined() } ?? ""
      let onBeat = current.map { groups[$0].contains { s.syllables[$0].beat == true } } ?? false
      out.append(Piece(text: text, marks: marks, onBeat: onBeat, startsWord: wordStart))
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

  /// What VoiceOver reads for a line: the line, how many beats it should have, where the beats fall, stresses off the
  /// beat, beats on light syllables, words not in the dictionary, then the notes.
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
