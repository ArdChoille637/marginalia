import Foundation
import MarginaliaKit

/// Beat view, text side: which lines the panel scans, and how the writer's meter choice is kept. No dictionary needed.
func beatPassageChecks() {
  print("Beat view passage")
  func at(_ text: String, _ caretIn: String, length: Int = 0, common: Bool = false) -> BeatPassage? {
    let loc = (text as NSString).range(of: caretIn).location
    return BeatPassage.at(text, selection: NSRange(location: loc, length: length), commonMetre: common)
  }
  let doc = "# Title\n\nLine one\nLine two\n\nLine three\nLine four\n"
  let st = at(doc, "two")
  check(st?.lines == ["Line one", "Line two"] && st?.firstLine == 2 && st?.caretLine == 1 && st?.scope == .stanza
        && st?.truncated == false, "cursor: its stanza, between the blank lines (\(st?.lines ?? []))")
  let blankLine = (doc as NSString).range(of: "\n\nLine three").location + 1
  check(BeatPassage.at(doc, selection: NSRange(location: blankLine, length: 0)) == nil && at(doc, "Title") == nil,
        "cursor on a blank line or a heading: nothing to show")
  check(BeatPassage.at(doc, selection: NSRange(location: (doc as NSString).length, length: 0)) == nil,
        "cursor on the empty line after the last line break: nothing to show")
  check(BeatPassage.at("", selection: NSRange(location: 0, length: 0)) == nil, "empty document: nothing to show")

  let twoLoc = (doc as NSString).range(of: "two").location
  let threeEnd = NSMaxRange((doc as NSString).range(of: "three"))
  let sel = BeatPassage.at(doc, selection: NSRange(location: twoLoc, length: threeEnd - twoLoc))
  check(sel?.lines == ["Line two", "", "Line three"] && sel?.scope == .selection && sel?.firstLine == 3,
        "selection: every line it touches, the blank line kept as a stanza break (\(sel?.lines ?? []))")
  let fourStart = (doc as NSString).range(of: "Line four").location
  let toLineStart = BeatPassage.at(doc, selection: NSRange(location: twoLoc, length: fourStart - twoLoc))
  check(toLineStart?.lines == ["Line two", "", "Line three"], "a selection ending at a line's start doesn't take that line")
  let blanks = BeatPassage.at(doc, selection: NSRange(location: 6, length: 3))
  check(blanks == nil, "a selection of only a heading and blank lines: nothing to show")
  let cm = BeatPassage.at(doc, selection: NSRange(location: twoLoc, length: 3), commonMetre: true)
  check(cm?.lines == ["Line one", "Line two"] && cm?.firstLine == 2,
        "common metre: a selection widens back to its stanza's first line, so odd and even lines count right")

  let md = "To be,  \nor not\\\n> quoted line\n>\n> after\n"
  check(at(md, "or not")?.lines == ["To be,", "or not", "quoted line"],
        "Markdown line-break marks and block-quote marks are taken off; a bare > ends the stanza")
  check(at(md, "after")?.lines == ["after"], "a blank block-quote line ends the stanza")

  let fm = "---\ntitle: Song\n---\nA line here\n"
  check(at(fm, "title") == nil && at(fm, "A line")?.lines == ["A line here"], "YAML front matter is never scanned")
  let fence = "Verse one\n```\ncode here\n```\nVerse two\n"
  check(at(fence, "code") == nil && at(fence, "one")?.lines == ["Verse one"] && at(fence, "two")?.lines == ["Verse two"],
        "a code fence and what's in it end the stanza and are never scanned")
  let heads = "#hashtag line\n### Real heading\nAfter it\n* * *\nNext\n"
  check(at(heads, "hashtag")?.lines == ["#hashtag line"] && at(heads, "After")?.lines == ["After it"],
        "# with no space is verse; ### Heading and * * * end the stanza")
  let crlf = "First line\r\nSecond line\r\n\r\nThird\r\n"
  check(at(crlf, "Second")?.lines == ["First line", "Second line"], "Windows line endings")
  let wide = "“Oh”—😀 we sang\nand the night\n"
  let w = at(wide, "night")
  check(w?.lines == ["“Oh”—😀 we sang", "and the night"] && w?.caretLine == 1,
        "offsets count as the editor counts (UTF-16): emoji and curly quotes before the cursor")

  let long = (1...50).map { "Line number \($0)" }.joined(separator: "\n")
  let lp = at(long, "Line number 25")
  check(lp?.lines.count == BeatPassage.maxLines && lp?.truncated == true && lp?.caretLine.map { lp!.lines[$0] } == "Line number 25",
        "a stanza over 40 lines: 40 around the cursor (first \(lp?.firstLine ?? -1))")
  let lpEnd = at(long, "Line number 50")
  check(lpEnd?.lines.last == "Line number 50" && lpEnd?.lines.count == 40, "near the end the window stops at the stanza's end")
  let lc = at(long, "Line number 24", common: true)
  check(lc.map { $0.firstLine % 2 == 0 } == true && lc?.lines.count == 40,
        "common metre: a cut starts an even number of lines into the stanza (first \(lc?.firstLine ?? -1))")
  let lsel = BeatPassage.at(long, selection: NSRange(location: 0, length: (long as NSString).length))
  check(lsel?.lines.first == "Line number 1" && lsel?.lines.count == 40 && lsel?.truncated == true,
        "a selection over 40 lines: its first 40")

  beatReviewFixChecks()
  beatReview2Checks()

  print("Beat view choice")
  let choices: [BeatChoice] = [.plain, .commonMetre, .meter(Meter(.iambic, feet: 5)), .meter(Meter(.dactylic, feet: 1)),
                               .meter(Meter(.trochaic, feet: 8))]
  check(choices.allSatisfy { BeatChoice(storageKey: $0.storageKey) == $0 }, "every choice survives being stored")
  check(["", "iambic", "iambic 0", "iambic 9", "spondaic 4", "iambic five", "common metre", "Plain"]
          .allSatisfy { BeatChoice(storageKey: $0) == nil },
        "a damaged or unknown setting reads as not chosen, never as a guess")
  check(BeatChoice.meter(Meter(.iambic, feet: 5)).label == "Iambic pentameter (5 beats a line)"
        && BeatChoice.meter(Meter(.anapestic, feet: 1)).label == "Anapestic monometer (1 beat a line)",
        "the choice in words: \(BeatChoice.meter(Meter(.iambic, feet: 5)).label)")
}

/// One check per defect the 2026-12-03 beat view review confirmed (BP-1 … BP-7, choice storage).
func beatReviewFixChecks() {
  print("Beat view passage: review fixes")
  func at(_ text: String, _ caretIn: String, length: Int = 0, common: Bool = false) -> BeatPassage? {
    let loc = (text as NSString).range(of: caretIn).location
    return BeatPassage.at(text, selection: NSRange(location: loc, length: length), commonMetre: common)
  }
  func lines(_ n: Int) -> String { (1...n).map { "Line \($0)" }.joined(separator: "\n") }

  // BP-1: a common-metre selection deep in a long stanza keeps the selected lines (one line back for parity).
  let sixty = lines(60)
  let s50 = (sixty as NSString).range(of: "Line 50").location
  let s55 = NSMaxRange((sixty as NSString).range(of: "Line 55"))
  let bp1 = BeatPassage.at(sixty, selection: NSRange(location: s50, length: s55 - s50), commonMetre: true)
  check(bp1?.lines.first == "Line 49" && bp1?.lines.last == "Line 55" && bp1?.caretLine == 1 && bp1?.truncated == false,
        "BP-1: common metre, lines 50–55 of a 60-line stanza: shows 49–55, not lines 1–40 (\(bp1?.lines.first ?? "nil")…)")
  let bp1b = BeatPassage.at(lines(41), selection: NSRange(location: (lines(41) as NSString).range(of: "Line 41").location, length: 7),
                            commonMetre: true)
  check(bp1b?.lines == ["Line 41"] && bp1b?.caretLine == 0, "BP-1: the last line of a 41-line stanza, selected, is the one shown")

  // BP-2: in common metre the cursor's own line always stays in the 40-line window.
  var keepsCaret = true
  for n in [41, 43, 45, 51, 61] {
    let t = lines(n)
    for k in [1, 20, n - 1, n] {
      let p = at(t, k == n ? "Line \(k)" : "Line \(k)\n", common: true)
      let caretOK = p?.caretLine.map { p!.lines[$0] == "Line \(k)" } == true
      let parityOK = p.map { $0.firstLine % 2 == 0 } == true
      if !caretOK || !parityOK { keepsCaret = false; print("     n=\(n) k=\(k): \(p?.firstLine ?? -1) caret \(p?.caretLine ?? -1)") }
    }
  }
  check(keepsCaret, "BP-2: common metre, stanzas of 41–61 lines: the cursor's line is always shown, at an even offset")

  // BP-3: HTML line breaks, spaces and references are taken off; a line of only <br> ends the stanza.
  let html = "Because I could not stop for Death<br>\n&nbsp;&nbsp;He kindly stopped for me<br/>\n<br>\nWe slowly drove &mdash; He knew no haste\n"
  check(at(html, "He kindly")?.lines == ["Because I could not stop for Death", "He kindly stopped for me"]
        && at(html, "slowly")?.lines == ["We slowly drove — He knew no haste"],
        "BP-3: <br>, <br/>, &nbsp; and &mdash; are taken off or turned into their characters; a <br> line ends the stanza")
  check(at("Tom &amp; Jerry, a < b <i>said</i>\n", "Tom")?.lines == ["Tom & Jerry, a < b said"],
        "BP-3: &amp; becomes &, real tags go, a bare < stays")

  // BP-4: comments are left out and don't end the stanza (common metre keeps counting through them).
  let cm = "<!-- draft two -->\nBecause I could not stop for Death\n%% fix this %%\nHe kindly stopped for me\n<!--\nnote to self\n-->\nThe Carriage held <!-- or bore --> but just Ourselves\n%%\nmore notes\n%%\nAnd Immortality.\n"
  let c4 = at(cm, "kindly", common: true)
  check(c4?.lines == ["Because I could not stop for Death", "He kindly stopped for me", "The Carriage held but just Ourselves",
                      "And Immortality."] && c4?.caretLine == 1 && c4?.lineNumbers == [1, 3, 7, 11],
        "BP-4: one-line, multi-line and %% comments are left out without splitting the stanza; an inline one is taken off (\(c4?.lines ?? []))")
  check(at(cm, "note to self") != nil && at(cm, "note to self")?.caretLine == nil,
        "BP-4: the cursor on a comment line still shows its stanza, with no line highlighted")

  // BP-5: CommonMark fences: only a matching fence closes; a backtick in a backtick fence's info string isn't a fence.
  let fences = "````\ncode\n```\nstill code\n~~~\nstill code\n````\nVerse after\n\n``` not ` a fence\nVerse too\n"
  check(at(fences, "still code") == nil && at(fences, "Verse after")?.lines == ["Verse after"]
        && at(fences, "Verse too")?.lines == ["``` not ` a fence", "Verse too"],
        "BP-5: a fence closes only on the same character, at least as long; ``` with a ` after it is verse")
  let unclosed = "Verse\n```swift\nlet x = 1\n"
  check(at(unclosed, "let x") == nil && at(unclosed, "Verse")?.lines == ["Verse"], "BP-5: an unclosed fence runs to the end")

  // BP-6: Unicode line ends at the end of the text leave the cursor on an empty line.
  for end in ["\u{2028}", "\u{2029}", "\u{0085}"] {
    let t = "A line of verse" + end
    check(BeatPassage.at(t, selection: NSRange(location: (t as NSString).length, length: 0)) == nil,
          "BP-6: after U+\(String(end.unicodeScalars.first!.value, radix: 16, uppercase: true)) the cursor is on an empty line: nothing to show")
  }

  // BP-7: setext headings (one-line title over === or ---) end the stanza and name the section.
  let setext = "My Poem\n=======\nThe first line of verse\nThe second line\n\nPart Two\n--------\nMore verse here\n\nA stanza line\nits last line\n---\nAfter the rule\n"
  check(at(setext, "second line")?.lines == ["The first line of verse", "The second line"] && at(setext, "My Poem") == nil
        && at(setext, "second line")?.section.key == "My Poem" && at(setext, "More verse")?.section.key == "Part Two",
        "BP-7: a title over === or --- is a heading: not scanned, and it names the poem")
  check(at(setext, "its last")?.lines == ["A stanza line", "its last line"],
        "BP-7: --- under a two-line stanza is a rule, not a title (the verse stays)")

  // Sections: the nearest heading above, or "" for none.
  let multi = "Untitled opening line\n\n# Sonnet 18 ##\n\nShall I compare thee\n\n## Ballad\n\nIt was a summer evening\n"
  let d = BeatDocument(multi)
  check(d.section(at: 3).key == "" && d.section(at: (multi as NSString).range(of: "Shall").location).key == "Sonnet 18"
        && d.section(at: (multi as NSString).range(of: "summer evening").location).key == "Ballad",
        "sections: text before any heading is \"\"; closing #s are taken off the heading's name")

  // Choice storage: per document and section, follows a rename, forgets on request.
  print("Beat view choice storage")
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("marginalia-beats-\(UUID().uuidString)")
  try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  guard let db = try? AppDatabase(url: dir.appendingPathComponent("app.sqlite")) else { check(false, "temp database opens"); return }
  db.setBeatChoice("iambic 5", doc: "Poems.md", section: "Sonnet 18")
  db.setBeatChoice("common", doc: "Poems.md", section: "Ballad")
  db.setBeatChoice("plain", doc: "Other.md", section: "")
  check(db.beatChoices(doc: "Poems.md") == ["Sonnet 18": "iambic 5", "Ballad": "common"] && db.beatChoices(doc: "Other.md") == ["": "plain"],
        "choices are kept per document and per section")
  db.renameDoc(from: "Poems.md", to: "Collected.md")
  check(db.beatChoices(doc: "Poems.md").isEmpty && db.beatChoices(doc: "Collected.md").count == 2,
        "a renamed document keeps its choices; nothing is left at the old path")
  db.setBeatChoice(nil, doc: "Collected.md", section: "Ballad")
  db.clearBeatChoices(doc: "Other.md")
  check(db.beatChoices(doc: "Collected.md") == ["Sonnet 18": "iambic 5"] && db.beatChoices(doc: "Other.md").isEmpty,
        "choosing nothing forgets a section's choice; a new file at a path starts with none")
}
