import Foundation
import MarginaliaKit
import SQLite3

/// The fourth beat view review (2026-12-04) and its follow-up, at the MarginaliaKit level. Review 4 found that copies
/// of a refrain were told apart by counting from the top (A), that meter choices didn't keep up with their poems' first
/// lines (B), a migration of the stress_mark table (C+E) and the footer's note on hidden marks (D). Its fixes matched
/// lines by their neighbours, and skeptics broke them. The follow-up's rules, checked here:
/// - while a document is open, marks follow the editor's own edits (`BeatMarkedLines.edit`), never a match: a changed
///   line loses its marks, a deleted line takes them with it, an added line has none, every other line keeps its own;
/// - on opening, the stored layout is used when it fits exactly; otherwise a mark goes back only to the one line with
///   its text and both neighbours ("none" is a neighbour too), and anything less certain is dropped
///   (`BeatDocument.placeStored`);
/// - each meter choice is kept on its own, and dropped when its poem is gone or can't be told for certain
///   (`BeatChosenPoems`; review 5 replaced the review-4 matching, and these checks were brought up to date with it).
/// Every repro the skeptics used is here (A1, A2 cases 1 to 5, A3, B1, B2, B5); the panel-level side, with the real
/// model and edits sent the way the editor sends them, is in research/probes/beat-view-app/writer-marks/.
func beatReview4Checks() throws {
  print("Beat view: fourth review and follow-up (marks follow edits; drop rather than misplace)")

  /// A stand-in for the editor and the panel: the text, the marks on it, and the editor's edits.
  struct Pad {
    var text: NSMutableString
    var marks = BeatMarkedLines()
    init(_ t: String) { text = NSMutableString(string: t) }
    var doc: BeatDocument { BeatDocument(text as String) }
    func lines() -> [(text: String, ref: BeatLineRef, anchor: BeatLineAnchor)] { doc.verseLineRefs }
    /// The writer marks the `n`th line with text `s` ("tag" `tag`: a mark on word `tag`).
    mutating func mark(_ s: String, _ n: Int = 0, tag: Int) {
      let l = lines().filter { $0.text == s }[n]
      marks.set([WriterStress(stressed: true, word: tag, part: 0, of: 1)], at: l.ref, text: doc.key(at: l.ref) ?? s, anchor: l.anchor,
                layout: doc.layoutKey, copies: doc.copies(ofText: s))
    }
    /// The tag shown on each line with text `s`, in order (nil: none).
    func tags(_ s: String) -> [Int?] { lines().filter { $0.text == s }.map { marks.marks(at: $0.ref, text: $0.text)?.first?.word } }
    /// One edit, as the editor reports it.
    mutating func edit(_ r: NSRange, _ with: String) {
      text.replaceCharacters(in: r, with: with)
      let n = (with as NSString).length
      _ = marks.edit(in: text, editedRange: NSRange(location: r.location, length: n), changeInLength: n - r.length)
    }
    func range(_ s: String, _ n: Int = 0) -> NSRange {
      var r = NSRange(location: NSNotFound, length: 0), from = 0
      for _ in 0...n { r = text.range(of: s, range: NSRange(location: from, length: text.length - from)); from = NSMaxRange(r) }
      return r
    }
    mutating func replace(_ s: String, _ n: Int = 0, with t: String) { edit(range(s, n), t) }
    mutating func type(_ s: String, at loc: Int) {
      var l = loc
      for u in s.utf16 { edit(NSRange(location: l, length: 0), String(utf16CodeUnits: [u], count: 1)); l += 1 }
    }
    mutating func backspaces(_ n: Int, at loc: Int) { for k in 0..<n { edit(NSRange(location: loc - k - 1, length: 1), "") } }
    /// What the database would hold now (the stored forms brought up to date with the text).
    func saved() -> [BeatLineAnchor: AppDatabase.StressLine] { var m = marks; m.reanchor(doc); return m.stored }
    /// The document saved and opened again.
    mutating func reopen() { marks = BeatMarkedLines(placing: saved(), in: doc) }
    /// The document saved, changed in another program to `t`, then opened.
    mutating func openChanged(_ t: String) { let s = saved(); text = NSMutableString(string: t); marks = BeatMarkedLines(placing: s, in: doc) }
  }

  // The edit rules, line by line.
  let L1 = "The woods are lovely, dark and deep,", L2 = "But I have promises to keep,", L3 = "And miles to go before I sleep,"
  func three() -> Pad { var p = Pad("\(L1)\n\(L2)\n\(L3)\n"); p.mark(L1, tag: 1); p.mark(L2, tag: 2); p.mark(L3, tag: 3); return p }
  var e = three()
  e.edit(NSRange(location: e.range(L2).location + 4, length: 0), "x")
  check(e.tags(L1) == [1] && e.tags(L3) == [3] && e.lines().map(\.text).contains("But xI have promises to keep,") && e.marks.markCount == 2,
        "edit: a letter typed inside a line drops that line's marks only")
  e = three()
  e.edit(NSRange(location: NSMaxRange(e.range(L1)), length: 0), "\n")
  check(e.tags(L1) == [1] && e.tags(L2) == [2] && e.tags(L3) == [3], "edit: Return at the end of a line keeps every line's marks")
  e = three()
  e.edit(NSRange(location: e.range(L2).location, length: 0), "\n")
  check(e.tags(L2) == [2] && e.marks.markCount == 3, "edit: Return at the start of a line moves it down with its marks")
  e = three()
  e.edit(NSRange(location: e.range(L2).location, length: 0), "So ")
  check(e.tags(L2) == [] && e.marks.markCount == 2, "edit: text typed at the very start of a line changes it (its marks go)")
  e = three()
  e.edit(NSRange(location: NSMaxRange(e.range(L2)), length: 0), " now")
  check(e.marks.markCount == 2 && e.tags(L1) == [1] && e.tags(L3) == [3], "edit: text typed at the very end of a line changes it")
  e = three()
  e.edit(NSRange(location: NSMaxRange(e.range(L1)), length: 1), "")
  check(e.marks.markCount == 1 && e.tags(L3) == [3], "edit: two lines joined (the line break deleted): both lose their marks")
  e = three()
  e.edit(NSRange(location: e.range(L2).location, length: e.range(L2).length + 1), "")
  check(e.marks.markCount == 2 && e.tags(L1) == [1] && e.tags(L3) == [3], "edit: a line deleted takes its marks with it; the others keep theirs")
  e = three()
  e.edit(NSRange(location: 0, length: 0), "\(L3)\n\(L2)\n\n")
  check(e.tags(L2) == [nil, 2] && e.tags(L3) == [nil, 3] && e.tags(L1) == [1], "edit: copies pasted above have no marks; the originals keep theirs")
  var crlf = Pad("\(L1)\r\n\(L2)\r\n"); crlf.mark(L2, tag: 2)
  crlf.edit(NSRange(location: 0, length: 0), "Whose woods these are I think I know.\r\n")
  var ls = Pad("\(L1)\u{2028}\(L2)\n"); ls.mark(L2, tag: 2)
  ls.edit(NSRange(location: 0, length: 3), "A")
  check(crlf.tags(L2) == [2] && ls.tags(L2) == [2], "edit: CRLF and U+2028 line ends move a line like any other")
  var bad = three()
  check(!bad.marks.edit(in: bad.text, editedRange: NSRange(location: 5, length: 999), changeInLength: 0) && bad.marks.isEmpty,
        "edit: an edit that doesn't fit the text: nothing kept (the model reads the marks again from the database)")
  var br = Pad("\(L1)<br>\(L3)\n\(L2)\n"); br.mark(L3, tag: 3); br.mark(L1, tag: 1)
  br.edit(NSRange(location: 0, length: 0), "\(L2)\n")
  check(br.tags(L3) == [3] && br.tags(L1) == [1], "edit: the parts of a line broken with <br> keep their own marks as it moves")
  var hid = three()
  hid.edit(NSRange(location: 0, length: 0), "<!--\n")
  check(hid.tags(L2).isEmpty && hid.marks.markCount == 3, "edit: a comment opened above hides the lines; their marks are kept, not shown")
  hid.edit(NSRange(location: 4, length: 0), " -->")
  check(hid.tags(L1) == [1] && hid.tags(L2) == [2] && hid.tags(L3) == [3], "edit: the comment closed: the marks show again")

  // A1: a refrain at the end of the poem (a chorus couplet).
  let C1 = "And the wind and the rain,", C2 = "For the rain it raineth every day.", C2x = "For the rain it raineth all the day."
  let song = "First verse line of the song,\n\(C1)\n\(C2)\n\nSecond verse line of the song,\n\(C1)\n\(C2)\n"
  func chorus() -> Pad { var p = Pad(song); p.mark(C2, 0, tag: 1); p.mark(C2, 1, tag: 2); return p }
  var a1 = chorus()
  a1.replace(C2, 0, with: C2x)
  check(a1.tags(C2) == [2] && a1.tags(C2x) == [nil], "A1 (c) the top C2 edited: the bottom keeps its own tag 2 (\(a1.tags(C2)))")
  a1.reopen()
  check(a1.tags(C2) == [2] && a1.tags(C2x) == [nil], "A1 (c) and after reopening")
  a1 = chorus()
  a1.edit(NSRange(location: 0, length: a1.range("Second verse").location), "")
  check(a1.tags(C2) == [2], "A1 (b) the first stanza deleted: the C2 left keeps its own tag 2 (\(a1.tags(C2)))")
  a1.reopen()
  check(a1.tags(C2) == [2], "A1 (b) and after reopening")
  a1 = chorus()
  a1.edit(NSRange(location: 0, length: 0), "A new verse line on top,\n\(C1)\n\(C2)\n\n")
  check(a1.tags(C2) == [nil, 1, 2], "A1 (a) a stanza 'new verse / C1 / C2' added above: the new copy has none (\(a1.tags(C2)))")
  a1.reopen()
  check(a1.tags(C2) == [nil, 1, 2], "A1 (a) and after reopening (\(a1.tags(C2)))")
  // Review 5: made in another program, each of these changes how many lines read C2, so every C2 mark is dropped
  // (never moved to another copy).
  let outside: [(String, String, [Int?])] = [
    ("(c)", song.replacingOccurrences(of: "\(C2)\n\nSecond", with: "\(C2x)\n\nSecond"), [nil]),
    ("(b)", "Second verse line of the song,\n\(C1)\n\(C2)\n", [nil]),
    ("(a)", "A new verse line on top,\n\(C1)\n\(C2)\n\n" + song, [nil, nil, nil]),
  ]
  for (name, t, want) in outside {
    var p = chorus(); p.openChanged(t)
    check(p.tags(C2) == want, "A1 \(name) made in another program, then opened: the number of C2 lines changed, so their marks are dropped: \(p.tags(C2)) (want \(want))")
  }

  // A2: an edited or deleted copy's marks never come back on another line.
  let R = "Do not go gentle into that good night,", Rx = "Do not go gently into that good night,"
  let two = "First opening line is here,\n\(R)\nFirst closing line is here.\n\nSecond opening line is here,\n\(R)\nSecond closing line is here.\n"
  var x = Pad(two); x.mark(R, 0, tag: 1); x.mark(R, 1, tag: 2)
  x.replace(R, 0, with: Rx)
  x.edit(NSRange(location: x.text.length, length: 0), "\nThird opening line is here,\n\(R)\nThird closing line is here.\n")
  check(x.tags(R) == [2, nil] && x.tags(Rx) == [nil], "A2 (1) top R edited, a third stanza pasted at the end: the new R has none (\(x.tags(R)))")
  x.reopen()
  check(x.tags(R) == [2, nil] && x.tags(Rx) == [nil], "A2 (1) and after reopening")
  x = Pad(two); x.mark(R, 0, tag: 1); x.mark(R, 1, tag: 2)
  x.edit(NSRange(location: 0, length: x.range("Second opening").location), "")
  x.type("\nNew opening line is here,\n\(R)\nNew closing line is here.\n", at: x.text.length)
  check(x.tags(R) == [2, nil], "A2 (2) first stanza deleted, a new stanza with R typed at the end: the new R has none (\(x.tags(R)))")
  x.reopen()
  check(x.tags(R) == [2, nil], "A2 (2) and after reopening")
  let A2 = "Rage, rage against the dying of the light."
  let vil = "\(R)\nOld age should burn and rave at close of day;\n\(A2)\n\nGood men, the last wave by, crying how bright\nTheir frail deeds might have danced in a green bay,\n\(R)\n\nWild men who caught and sang the sun in flight,\nAnd learn, too late, they grieved it on its way,\n\(A2)\n\nGrave men, near death, who see with blinding sight\nBlind eyes could blaze like meteors and be gay,\n\(R)\n"
  func villanelle() -> Pad {
    var p = Pad(vil)
    p.mark(R, 0, tag: 1); p.mark(R, 1, tag: 2); p.mark(R, 2, tag: 3); p.mark(A2, 0, tag: 4); p.mark(A2, 1, tag: 5)
    return p
  }
  x = villanelle()
  x.edit(NSRange(location: NSMaxRange(x.range(R, 1)), length: 0), "\n\(A2)")
  let s3 = x.range(A2, 2)
  x.edit(NSRange(location: s3.location, length: s3.length + 1), "")
  check(x.tags(A2) == [4, nil] && x.tags(R) == [1, 2, 3],
        "A2 (3) villanelle: an A2 inserted under stanza 2's A1, then stanza 3's A2 deleted: the inserted line has none (\(x.tags(A2)))")
  x.reopen()
  check(x.tags(A2) == [4, nil] && x.tags(R) == [1, 2, 3], "A2 (3) and after reopening")
  x = villanelle()
  x.marks.remove(at: x.lines().filter { $0.text == R }[2].ref)   // Clear my marks on stanza 4
  x.reopen()
  x.replace(R, 0, with: Rx)
  check(x.tags(R) == [2, nil] && x.tags(Rx) == [nil], "A2 (4) stanza 4 cleared, reopened, the top A1 edited: stanza 4 stays clear (\(x.tags(R)))")
  x.reopen()
  check(x.tags(R) == [2, nil], "A2 (4) and after reopening")
  let st = "x one\n\(R)\nx two\n"
  func threeStanzas() -> Pad { var p = Pad(st + "\n" + st + "\n" + st); p.mark(R, 0, tag: 1); p.mark(R, 1, tag: 2); p.mark(R, 2, tag: 3); return p }
  x = threeStanzas()
  x.replace(R, 1, with: Rx); x.replace("x one", 2, with: "y one"); x.replace("x two", 2, with: "y two")
  check(x.tags(R) == [1, 3], "A2 (5) middle R edited, both neighbours of the third R changed: the third keeps its own (\(x.tags(R)))")
  x.reopen()
  check(x.tags(R) == [1, 3], "A2 (5) and after reopening")
  x = threeStanzas()
  x.replace(R, 1, with: Rx)
  let third = x.range("x one", 2)
  x.edit(NSRange(location: third.location, length: NSMaxRange(x.range("x two", 2)) - third.location), "y one\n\(R)\ny two")
  check(x.tags(R) == [1, nil], "A2 (5) the third stanza pasted over in one go: its R (inside the paste) has none, never the middle copy's (\(x.tags(R)))")
  x.reopen()
  check(x.tags(R) == [1, nil], "A2 (5) and after reopening")

  // A3: twins side by side, one emptied and retyped key by key.
  var tw = Pad("Above it all the sky is wide,\n\(R)\n\(R)\nBelow it all the river runs.\n"); tw.mark(R, 0, tag: 1); tw.mark(R, 1, tag: 2)
  let first = tw.range(R)
  tw.backspaces(first.length, at: NSMaxRange(first))
  check(tw.tags(R) == [2], "A3 the first twin emptied key by key (a stanza break for a moment): the second keeps its own")
  tw.type("A brand new line of verse,", at: first.location)
  check(tw.tags(R) == [2] && tw.tags("A brand new line of verse,") == [nil], "A3 then retyped: the second twin keeps tag 2, the new line has none")
  tw.reopen()
  check(tw.tags(R) == [2], "A3 and after reopening")

  // Opening: the stored layout when it fits; otherwise only the certain.
  let rep = "a line before\n\(R)\na line after\n"
  var ex = Pad(rep + "\n" + rep); ex.mark(R, 0, tag: 1); ex.mark(R, 1, tag: 2)
  ex.reopen()
  check(ex.tags(R) == [1, 2], "open: a whole stanza repeated, nothing changed: each copy gets its own back (the stored layout fits)")
  ex.openChanged(rep + "\n" + rep + "\nOne more line, added elsewhere.\n")
  check(ex.tags(R) == [nil, nil], "open: the same after a change elsewhere in another program: the copies can't be told apart, so both are dropped (never swapped)")
  var nb = Pad(two); nb.mark(R, 0, tag: 1); nb.mark(R, 1, tag: 2)
  nb.openChanged(two.replacingOccurrences(of: "First closing line is here.", with: "First closing line, changed."))
  check(nb.tags(R) == [nil, nil],
        "open (review 5): a refrain's neighbour changed in another program: every copy of it loses its marks (a repeated line is placed all or none)")
  var edge = Pad("\(R)\nmiddle\n\(R)\n"); edge.mark(R, 1, tag: 2)
  edge.openChanged("\(R)\nmiddle\n\(R)\nmore\n")
  check(edge.tags(R) == [nil, nil], "open: the bottom copy had no line below and now has one: dropped, not moved ('none' is a neighbour too)")
  edge = Pad("\(R)\nmiddle\n\(R)\n"); edge.mark(R, 1, tag: 2)
  edge.openChanged("new top\n\n\(R)\nmiddle\n\(R)\n")
  check(edge.tags(R) == [nil, 2], "open: a line added above the top copy: the bottom copy still fits and keeps its own")
  let d = BeatDocument(two)
  check(d.layoutKey == BeatDocument(two + "\n\n").layoutKey && d.layoutKey != BeatDocument(two.replacingOccurrences(of: "First", with: "Frist")).layoutKey,
        "the layout key is the verse lines in order: blank lines don't change it, a changed line does")

  // The stored forms: brought up to date with the text.
  var up = Pad(two); up.mark(R, 0, tag: 1)
  up.replace("First closing line is here.", with: "First closing line, revised.")
  check(up.tags(R) == [1, nil] && up.saved().keys.first?.below == "First closing line, revised.",
        "stored form: the neighbour edited: the mark stays, and is stored with the new neighbour")
  var both = Pad("x\n\(R)\n"); both.mark(R, tag: 1)
  both.edit(NSRange(location: 0, length: 0), "<!--\n")
  let hidden = both.saved()
  check(hidden.values.first?.layout == "" && hidden.keys.first?.text == R, "stored form: a line hidden for now keeps its old stored form, with no layout")

  // B. Meter choices (ported in review 5: each choice now follows the editor's edits by its poem's heading line,
  // `BeatChosenPoems`; the same scenarios as review 4's checks).
  let u0 = "# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n"
  let ana = BeatChoice.meter(Meter(.anapestic, feet: 4)), iam4 = BeatChoice.meter(Meter(.iambic, feet: 4))
  var cp = ChoicePad(u0); cp.choose(ana, "Untitled\u{1F}2")
  cp.replace("Beta line here", with: "Beta line here, revised")
  check(cp.keys() == ["Untitled\u{1F}2": "anapestic 4"] && cp.rows()["Untitled\u{1F}2"]?.opening == "beta line here revised",
        "B the first line revised: the choice stays, with the revised line")
  cp.insert("# Untitled\n\nGamma line here\n\n", before: "# Untitled\n\nBeta")
  check(cp.keys() == ["Untitled\u{1F}3": "anapestic 4"], "B then a third Untitled added between: the choice stays on the revised poem (\(cp.keys()))")
  cp = ChoicePad(u0); cp.choose(ana, "Untitled\u{1F}2")
  cp.replace("Beta line here", with: "Gamma line here\n\n# Untitled\n\nBeta line here, revised")
  check(cp.keys().isEmpty,
        "B5 both in one edit (first line covered by a paste that adds a same-named poem): can't be told, so the choice is dropped, never moved (\(cp.keys()))")
  let chorusLine = "Sing it loud and sing it clear"
  let g0 = "# Verse\n\nWalking down the road alone\n\n# Chorus\n\n\(chorusLine)\n\n# Verse\n\nBeta line here\n\n# Chorus\n\n\(chorusLine)\n"
  cp = ChoicePad(g0); cp.choose(iam4, "Chorus"); cp.choose(ana, "Verse\u{1F}2")
  cp.replace("Beta line here", with: "Beta line here, revised")
  check(cp.keys() == ["Chorus": "iambic 4", "Verse\u{1F}2": "anapestic 4"] && cp.rows()["Verse\u{1F}2"]?.opening == "beta line here revised",
        "B1 two identical choruses (one with a choice) don't stop the verse's choice keeping up with its first line")
  cp.insert("# Verse\n\nGamma line here\n\n", before: "# Verse\n\nBeta")
  check(cp.keys() == ["Chorus": "iambic 4", "Verse\u{1F}3": "anapestic 4"], "B1 then a verse added above it: the revised verse keeps anapestic, the new one has none")
  cp = ChoicePad("# Spring\n\nSpring is here again\n\n" + u0); cp.choose(iam4, "Spring"); cp.choose(ana, "Untitled\u{1F}2")
  cp.replace("# Spring", with: "# Summer")
  check(cp.keys() == ["Untitled\u{1F}2": "anapestic 4"], "B2 a heading with a choice renamed: that choice goes at once (DECISIONS 2026-12-03)")
  cp.replace("Beta line here", with: "Beta line here, revised")
  cp.insert("# Untitled\n\nGamma line here\n\n", before: "# Untitled\n\nBeta")
  check(cp.keys() == ["Untitled\u{1F}3": "anapestic 4"], "B2 and it doesn't stop the others keeping up: the revised poem keeps anapestic when a poem is added above")
  cp = ChoicePad(u0); cp.choose(.plain, "Untitled\u{1F}2")
  check(cp.keys() == ["Untitled\u{1F}2": "plain"], "B nothing changed: kept")
  cp.edit(NSRange(location: 0, length: cp.range("# Untitled\n\nBeta").location), "")
  check(cp.keys() == ["Untitled": "plain"], "B the poem above removed: the choice moves up with its poem")
  cp = ChoicePad(u0); cp.choose(.plain, "Untitled\u{1F}2")
  cp.edit(NSRange(location: cp.range("\n\n# Untitled\n\nBeta").location, length: cp.text.length - cp.range("\n\n# Untitled\n\nBeta").location), "\n")
  check(cp.keys().isEmpty, "B the poem with the choice deleted: the choice goes")
  let dup = "# C\n\nsame\n\n# C\n\nsame\n"
  cp = ChoicePad(dup); cp.choose(.plain, "C")
  cp.insert("\n# C\n\nsame\n", at: cp.text.length)
  check(cp.keys() == ["C": "plain"], "B two poems with the same first line, a third copy added below: the choice stays on its own heading (the edits tell)")
  cp = ChoicePad(dup); cp.choose(.plain, "C")
  cp.insert("# C\n\nnew one\n\n", at: 0)
  check(cp.keys() == ["C\u{1F}2": "plain"], "B another poem of that name added on top: the choice moves down with its heading")
  cp = ChoicePad("x\n"); cp.choose(.plain, "")
  cp.edit(NSRange(location: 0, length: 2), "")
  check(cp.keys().isEmpty, "B a document with no headings: the writer clears the text to start again: the choice goes (review 6: what is written next is a new poem)")

  // D. The footer's note on marks this reading leaves out.
  let iamb = BeatChoice.meter(Meter(.iambic, feet: 5))
  check(iamb.hiddenMarksNote(kept: 2, shown: 2) == nil && iamb.hiddenMarksNote(kept: 0, shown: 0) == nil,
        "R4-D: no note when every mark shows, or there are none")
  check(iamb.hiddenMarksNote(kept: 3, shown: 2)?.hasPrefix("One of your marks on these lines is on a syllable this meter leaves out") == true
        && iamb.hiddenMarksNote(kept: 4, shown: 2)?.hasPrefix("Some of your marks on these lines are on syllables this meter leaves out") == true,
        "R4-D: some hidden: \"One of\" or \"Some of\"")
  check(iamb.hiddenMarksNote(kept: 2, shown: 0)?.hasPrefix("All your marks on these lines are on syllables") == true
        && iamb.hiddenMarksNote(kept: 1, shown: 0)?.hasPrefix("Your mark on these lines is on a syllable") == true,
        "R4-D: all hidden: says all, never \"some\"")
  let plainNote = BeatChoice.plain.hiddenMarksNote(kept: 2, shown: 1) ?? ""
  check(plainNote.contains("plain stress") && !plainNote.lowercased().contains("meter"), "R4-D: under plain stress the note doesn't mention a meter")

  // C+E. The stress_mark table: made again (in one transaction), never migrated.
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("marginalia-r4-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  func raw(_ url: URL, _ sql: String) -> Bool {
    var h: OpaquePointer?
    guard sqlite3_open(url.path, &h) == SQLITE_OK else { return false }
    defer { sqlite3_close(h) }
    return sqlite3_exec(h, sql, nil, nil, nil) == SQLITE_OK
  }
  func columns(_ url: URL, _ table: String) -> [String] {
    var h: OpaquePointer?, stmt: OpaquePointer?, out: [String] = []
    guard sqlite3_open(url.path, &h) == SQLITE_OK else { return [] }
    defer { sqlite3_close(h) }
    guard sqlite3_prepare_v2(h, "PRAGMA table_info(\(table))", -1, &stmt, nil) == SQLITE_OK else { return [] }
    while sqlite3_step(stmt) == SQLITE_ROW { out.append(String(cString: sqlite3_column_text(stmt, 1))) }
    sqlite3_finalize(stmt)
    return out
  }
  let shapeA = dir.appendingPathComponent("a.sqlite"), shapeB = dir.appendingPathComponent("b.sqlite")
  let shapeC = dir.appendingPathComponent("c.sqlite"), bad2 = dir.appendingPathComponent("bad.sqlite")
  let shapeD = dir.appendingPathComponent("d0.sqlite")
  check(raw(shapeA, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, syllable INTEGER NOT NULL, mark TEXT NOT NULL, word INTEGER, part INTEGER, ts REAL NOT NULL, PRIMARY KEY(doc, line, syllable));
    INSERT INTO stress_mark VALUES('p.md', 'Th'' eternal summer gilds them yet', 1, '/', 1, 0, 1);
    """) && raw(shapeB, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, copy INTEGER NOT NULL, word INTEGER NOT NULL, part INTEGER NOT NULL, syllables INTEGER NOT NULL, mark TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, line, copy, word, part, syllables));
    INSERT INTO stress_mark VALUES('p.md', 'Th'' eternal summer gilds them yet', 0, 1, 0, 3, '/', 1);
    CREATE TABLE beat_choice(doc TEXT NOT NULL, section TEXT NOT NULL, choice TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, section));
    INSERT INTO beat_choice VALUES('p.md', '', 'iambic 4', 1);
    CREATE TABLE stress_mark_v1(doc TEXT, line TEXT);
    """) && raw(shapeC, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, above TEXT NOT NULL, below TEXT NOT NULL, copy INTEGER NOT NULL, word INTEGER NOT NULL, part INTEGER NOT NULL, syllables INTEGER NOT NULL, mark TEXT NOT NULL, ts REAL NOT NULL, PRIMARY KEY(doc, line, above, below, copy, word, part, syllables));
    INSERT INTO stress_mark VALUES('p.md', 'a line', '', '', 0, 0, 0, 1, '/', 1);
    """) && raw(shapeD, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, above TEXT NOT NULL, below TEXT NOT NULL, copy INTEGER NOT NULL, word INTEGER NOT NULL, part INTEGER NOT NULL, syllables INTEGER NOT NULL, mark TEXT NOT NULL, ts REAL NOT NULL, layout TEXT NOT NULL DEFAULT '', PRIMARY KEY(doc, line, above, below, copy, word, part, syllables));
    INSERT INTO stress_mark VALUES('p.md', 'a line', '', '', 0, 0, 0, 1, '/', 1, '1:abc');
    """), "R4-C: test databases with the four older stress_mark shapes (by syllable; by copy; with neighbours but no layout; with a layout but no count of copies, as review 4 left it)")
  let want = ["doc", "line", "above", "below", "copy", "word", "part", "syllables", "mark", "ts", "layout", "copies"]
  let dbA = try AppDatabase(url: shapeA), dbB = try AppDatabase(url: shapeB), dbC = try AppDatabase(url: shapeC), dbD = try AppDatabase(url: shapeD)
  check(dbA.stressMarks(doc: "p.md").isEmpty && dbB.stressMarks(doc: "p.md").isEmpty && dbC.stressMarks(doc: "p.md").isEmpty && dbD.stressMarks(doc: "p.md").isEmpty
        && [shapeA, shapeB, shapeC, shapeD].allSatisfy { columns($0, "stress_mark") == want } && columns(shapeB, "stress_mark_v1").isEmpty,
        "R4-C: any older table is dropped and made again in the current shape (no migration, no old mark carried over); the leftover stress_mark_v1 goes too")
  check(dbB.beatChoiceRows(doc: "p.md") == ["": AppDatabase.BeatChoiceRow(choice: "iambic 4", opening: "")],
        "R4-C: meter choices are kept (their table only gains the first-line and poems columns)")
  let line = BeatLineAnchor(text: "Th' eternal summer gilds them yet", above: "", below: "", copy: 0)
  dbB.setStressMarks([WriterStress(stressed: true, word: 1, part: 1, of: 3)], doc: "p.md", line: line, layout: "1:abc")
  let again = try AppDatabase(url: shapeB)
  check(again.stressLines(doc: "p.md") == [line: AppDatabase.StressLine(marks: [WriterStress(stressed: true, word: 1, part: 1, of: 3)], layout: "1:abc")],
        "R4-C: opening a current database again keeps its marks and their layout (nothing is dropped twice)")
  check(raw(bad2, """
    CREATE TABLE stress_mark(doc TEXT NOT NULL, line TEXT NOT NULL, syllable INTEGER NOT NULL, mark TEXT NOT NULL, word INTEGER, part INTEGER, ts REAL NOT NULL, PRIMARY KEY(doc, line, syllable));
    INSERT INTO stress_mark VALUES('p.md', 'a line', 1, '/', 1, 0, 1);
    CREATE TABLE other(x); CREATE INDEX beat_file ON other(x);
    """), "R4-E: a database whose setup will fail partway")
  var failed = false
  do { _ = try AppDatabase(url: bad2) } catch { failed = true }
  check(failed && columns(bad2, "stress_mark").contains("syllable") && columns(bad2, "thesis").isEmpty,
        "R4-E: the setup fails and is rolled back as a whole: the old table is still there, no new table was made")

  // Written in the background only over what was last read; a writer's change always.
  let db = try AppDatabase(url: dir.appendingPathComponent("d.sqlite"))
  let l0 = BeatLineAnchor(text: R, above: "", below: "x", copy: 0), l1 = BeatLineAnchor(text: R, above: "", below: "y", copy: 0)
  let mk = AppDatabase.StressLine(marks: [WriterStress(stressed: true, word: 0, part: 0, of: 1)], layout: "k1")
  db.setStressMarks(mk.marks, doc: "v.md", line: l0, layout: "k1")
  let before = db.stressLines(doc: "v.md")
  check(db.replaceStressLines([l1: mk], doc: "v.md", ifStill: before) && db.stressLines(doc: "v.md") == [l1: mk],
        "stored forms brought up to date in one go")
  check(!db.replaceStressLines([l0: mk], doc: "v.md", ifStill: before) && db.stressLines(doc: "v.md") == [l1: mk],
        "not written in the background when the database no longer holds what was last read")
  check(db.replaceStressLines([l0: mk], doc: "v.md", ifStill: nil) && db.stressLines(doc: "v.md") == [l0: mk], "a writer's own change is written")
  db.renameDoc(from: "v.md", to: "w.md")
  check(!db.replaceStressLines([l1: mk], doc: "v.md", ifStill: [l0: mk]) && db.stressLines(doc: "v.md").isEmpty,
        "never written in the background under a path the file has left (renamed)")
  let rows = ["Untitled\u{1F}2": AppDatabase.BeatChoiceRow(choice: "anapestic 4", opening: "beta line here")]
  db.setBeatChoices(rows, doc: "w.md")
  let revised = ["Untitled\u{1F}2": AppDatabase.BeatChoiceRow(choice: "anapestic 4", opening: "beta line here revised")]
  check(db.replaceBeatChoices(revised, doc: "w.md", ifStill: rows) && db.beatChoiceRows(doc: "w.md") == revised
        && !db.replaceBeatChoices(rows, doc: "w.md", ifStill: rows) && db.beatChoiceRows(doc: "w.md") == revised,
        "a choice's first line stored again only over what was last read")

  // Speed: opening a big poem with many marks; an edit with many marks.
  var big: [String] = [], stanzas = 0
  while big.count < 2000 {
    for k in 0..<3 { big.append("Line \(stanzas) \(k) of a long poem with several words in it,") }
    big.append(stanzas % 2 == 0 ? R : A2)
    big.append("")
    stanzas += 1
  }
  let bigText = big.joined(separator: "\n")
  var bp = Pad(bigText)
  let all = bp.lines()
  let refrainLines = all.filter { $0.text == R || $0.text == A2 }, others = all.filter { !($0.text == R || $0.text == A2) }
  let key = bp.doc.layoutKey
  for (k, l) in (Array(refrainLines.prefix(100)) + Array(others.prefix(100))).enumerated() {
    bp.marks.set([WriterStress(stressed: true, word: k, part: 0, of: 1)], at: l.ref, text: l.text, anchor: l.anchor, layout: key,
                 copies: bp.doc.copies(ofText: l.text))
  }
  db.replaceStressLines(bp.marks.stored, doc: "big.md", ifStill: nil)
  func timed(_ text: String) -> (ms: [Double], placed: Int) {
    var times: [Double] = [], placed = 0
    for _ in 0..<7 {
      let t0 = Date()
      let m = BeatMarkedLines(placing: db.stressLines(doc: "big.md"), in: BeatDocument(text))
      times.append(Date().timeIntervalSince(t0) * 1000); placed = m.markCount
    }
    return (times.sorted(), placed)
  }
  let same = timed(bigText), changed = timed(bigText + "\nOne more line at the end.\n")
  check(all.count >= 1600 && same.placed == 200 && same.ms[3] < 50,
        "a \(big.count)-line poem with 200 marks (100 on refrain copies), opened unchanged: read, parsed and placed in \(String(format: "%.1f", same.ms[3])) ms (middle of 7; slowest \(String(format: "%.1f", same.ms[6]))), every mark back, under 50")
  check(changed.ms[3] < 50 && changed.placed == 200,
        "the same, changed at the end in another program: \(String(format: "%.1f", changed.ms[3])) ms; every mark back (each copy told apart by both its neighbours) (\(changed.placed))")
  var ed = Pad(bigText); ed.marks = bp.marks
  let t0 = Date()
  for _ in 0..<200 { ed.edit(NSRange(location: 0, length: 0), "\n") }
  let perEdit = Date().timeIntervalSince(t0) * 1000 / 200
  check(ed.marks.markCount == 200 && perEdit < 1, "an edit moves 200 marked lines in \(String(format: "%.3f", perEdit)) ms (under 1)")
}
