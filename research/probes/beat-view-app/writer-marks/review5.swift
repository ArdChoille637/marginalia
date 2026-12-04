// Review-4 follow-up (2026-12-04): every repro the skeptics used to break the review-4 fixes, as checks on the real
// BeatModel. Edits reach the model the way the editor sends them: the edited range and the change in length (the
// editor's own edit hook, `BeatModel.textEdited`), then the text change.
import AppKit
import MarginaliaKit

/// One edit as the editor makes it: `range` of the text replaced with `with`.
@MainActor func edit(_ range: NSRange, _ with: String) {
  let ns = NSMutableString(string: app.text)
  ns.replaceCharacters(in: range, with: with)
  let n = (with as NSString).length
  b.textEdited(ns, editedRange: NSRange(location: range.location, length: n), changeInLength: n - range.length)
  app.text = ns as String
  b.textChanged()
}
/// The whole range of the `n`th occurrence of `s`.
@MainActor func rangeOf(_ s: String, occurrence n: Int = 0) -> NSRange {
  var r = NSRange(location: NSNotFound, length: 0), from = 0
  let ns = app.text as NSString
  for _ in 0...n { r = ns.range(of: s, range: NSRange(location: from, length: ns.length - from)); from = NSMaxRange(r) }
  return r
}
@MainActor func replace(_ s: String, occurrence n: Int = 0, with t: String) { edit(rangeOf(s, occurrence: n), t) }
/// Types `s` one character at a time at `loc`.
@MainActor func typeText(_ s: String, at loc: Int) {
  var l = loc
  for u in s.utf16 { edit(NSRange(location: l, length: 0), String(utf16CodeUnits: [u], count: 1)); l += 1 }
}
/// Presses Backspace `n` times with the cursor at `loc`.
@MainActor func backspaces(_ n: Int, at loc: Int) { for k in 0..<n { edit(NSRange(location: loc - k - 1, length: 1), "") } }
/// The new text as one edit over the part that changed (what selecting that part and pasting does).
@MainActor func pasteDiff(_ new: String) {
  let o = app.text as NSString, n = new as NSString
  var p = 0
  while p < o.length && p < n.length && o.character(at: p) == n.character(at: p) { p += 1 }
  var s = 0
  while s < o.length - p && s < n.length - p && o.character(at: o.length - 1 - s) == n.character(at: n.length - 1 - s) { s += 1 }
  edit(NSRange(location: p, length: o.length - p - s), n.substring(with: NSRange(location: p, length: n.length - p - s)))
}
/// Sets a stressed mark on syllable `k` of the `n`th line with text `s`.
@MainActor func markLine(_ s: String, occurrence n: Int = 0, syllable k: Int) async {
  await show(s, occurrence: n)
  await click(.stressed, syllable: k, "mark \(s.prefix(12))… (\(n)) syllable \(k)") { caretMarks()?.contains(k) == true }
}
@MainActor func marksOf(_ s: String, occurrence n: Int = 0) async -> [Int] { await shownMarks(s, occurrence: n) }
@MainActor func fresh(_ text: String, _ choice: BeatChoice = .plain) async {
  app.db!.clearStressMarks(doc: doc)
  await open(text)
  await show(text.split(separator: "\n").first { !$0.isEmpty && !$0.hasPrefix("#") }.map(String.init) ?? "")
  b.choose(choice)
}
func pause(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
@MainActor func choiceAt(_ s: String, occurrence n: Int = 0) async -> String {
  await show(s, occurrence: n)
  return "\(b.section?.key.replacingOccurrences(of: "\u{1F}", with: "#") ?? "-"):\(b.choice?.storageKey ?? "none")"
}

@MainActor func review5() async {
  let C1 = "And the wind and the rain,", C2 = "For the rain it raineth every day."
  let song = "First verse line of the song,\n\(C1)\n\(C2)\n\nSecond verse line of the song,\n\(C1)\n\(C2)\n"
  /// The chorus couplet song, the top C2 marked on syllable 0 ("tag 1") and the bottom C2 on syllable 2 ("tag 2").
  func chorus() async {
    await fresh(song)
    await markLine(C2, occurrence: 0, syllable: 0)
    await markLine(C2, occurrence: 1, syllable: 2)
  }
  print("\nReview-4 follow-up, A1: a refrain at the end of the poem (a chorus couplet)")
  await chorus()
  let a1set = [await marksOf(C2, occurrence: 0), await marksOf(C2, occurrence: 1)]
  check(a1set == [[0], [2]], "A1 set up: tag 1 on the top C2, tag 2 on the bottom C2 (\(a1set))")
  replace(C2, occurrence: 0, with: "For the rain it raineth all the day.")
  let c1 = await marksOf(C2), c1e = await marksOf("For the rain it raineth all the day.")
  check(c1 == [2] && c1e == [], "A1 (c) top C2 edited: the bottom C2 keeps its own tag 2 (\(c1)); the edited line has none (\(c1e))")
  await open(app.text)
  let c1r = await marksOf(C2), c1re = await marksOf("For the rain it raineth all the day.")
  check(c1r == [2] && c1re == [], "A1 (c) after reopening: still (\(c1r), \(c1re))")
  await chorus()
  edit(NSRange(location: 0, length: ("First verse line of the song,\n\(C1)\n\(C2)\n\n" as NSString).length), "")
  let b1 = await marksOf(C2)
  check(b1 == [2], "A1 (b) the first stanza deleted: the C2 left shows its own tag 2 (\(b1))")
  await open(app.text)
  let b1r = await marksOf(C2)
  check(b1r == [2], "A1 (b) after reopening: still tag 2 (\(b1r))")
  await chorus()
  edit(NSRange(location: 0, length: 0), "A new verse line on top,\n\(C1)\n\(C2)\n\n")
  let a1 = [await marksOf(C2, occurrence: 0), await marksOf(C2, occurrence: 1), await marksOf(C2, occurrence: 2)]
  check(a1 == [[], [0], [2]], "A1 (a) a stanza 'new verse / C1 / C2' added above: new none, old top tag 1, old bottom tag 2 (\(a1))")
  await open(app.text)
  let a1r = [await marksOf(C2, occurrence: 0), await marksOf(C2, occurrence: 1), await marksOf(C2, occurrence: 2)]
  check(a1r == [[], [0], [2]], "A1 (a) after reopening: still (\(a1r))")
  // The same three edits made in another program, then the file opened. Review 5: the number of copies of the C2
  // line changed each time, so which stored copy is which can't be told: every mark on that line is dropped (lost,
  // never moved onto another copy).
  for (name, text, want): (String, String, [[Int]]) in [
    ("(c)", song.replacingOccurrences(of: "\(C1)\n\(C2)\n\nSecond", with: "\(C1)\nFor the rain it raineth all the day.\n\nSecond"), [[]]),
    ("(b)", "Second verse line of the song,\n\(C1)\n\(C2)\n", [[]]),
    ("(a)", "A new verse line on top,\n\(C1)\n\(C2)\n\n" + song, [[], [], []]),
  ] {
    await chorus()
    await open(text)
    var got: [[Int]] = []
    for k in want.indices { got.append(await marksOf(C2, occurrence: k)) }
    check(got == want, "A1 \(name) made in another program, then opened: \(got) (want \(want))")
  }

  let R = "Do not go gentle into that good night,", Rx = "Do not go gently into that good night,"
  let two = "First opening line is here,\n\(R)\nFirst closing line is here.\n\nSecond opening line is here,\n\(R)\nSecond closing line is here.\n"
  func twoMarked() async {
    await fresh(two)
    await markLine(R, occurrence: 0, syllable: 0)
    await markLine(R, occurrence: 1, syllable: 2)
  }
  print("Review-4 follow-up, A2: marks of an edited or deleted copy never come back on another line")
  await twoMarked()
  replace(R, occurrence: 0, with: Rx)
  edit(NSRange(location: (app.text as NSString).length, length: 0), "\nThird opening line is here,\n\(R)\nThird closing line is here.\n")
  let x1 = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1), await marksOf(Rx)]
  check(x1 == [[2], [], []], "A2 (1) top R edited, then a third stanza pasted at the end: the new R has none (\(x1))")
  await open(app.text)
  let x1r = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1), await marksOf(Rx)]
  check(x1r == [[2], [], []], "A2 (1) after reopening: still (\(x1r))")
  await twoMarked()
  edit(NSRange(location: 0, length: ("First opening line is here,\n\(R)\nFirst closing line is here.\n\n" as NSString).length), "")
  typeText("\nNew opening line is here,\n\(R)\nNew closing line is here.\n", at: (app.text as NSString).length)
  let x2 = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1)]
  check(x2 == [[2], []], "A2 (2) first stanza deleted, a new stanza with R typed at the end: the new R has none (\(x2))")
  await open(app.text)
  let x2r = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1)]
  check(x2r == [[2], []], "A2 (2) after reopening: still (\(x2r))")

  let A1 = R, A2 = "Rage, rage against the dying of the light."
  let vil = "\(A1)\nOld age should burn and rave at close of day;\n\(A2)\n\nGood men, the last wave by, crying how bright\nTheir frail deeds might have danced in a green bay,\n\(A1)\n\nWild men who caught and sang the sun in flight,\nAnd learn, too late, they grieved it on its way,\n\(A2)\n\nGrave men, near death, who see with blinding sight\nBlind eyes could blaze like meteors and be gay,\n\(A1)\n"
  func villanelleMarked() async {
    await fresh(vil)
    await markLine(A1, occurrence: 0, syllable: 0); await markLine(A1, occurrence: 1, syllable: 1); await markLine(A1, occurrence: 2, syllable: 2)
    await markLine(A2, occurrence: 0, syllable: 0); await markLine(A2, occurrence: 1, syllable: 3)
  }
  await villanelleMarked()
  edit(NSRange(location: NSMaxRange(rangeOf(A1, occurrence: 1)), length: 0), "\n\(A2)")
  let s3 = rangeOf(A2, occurrence: 2)
  edit(NSRange(location: s3.location, length: s3.length + 1), "")
  let x3 = [await marksOf(A2, occurrence: 0), await marksOf(A2, occurrence: 1)]
  check(x3 == [[0], []], "A2 (3) villanelle: an A2 inserted under stanza 2's A1, then stanza 3's A2 deleted: the inserted line has none (\(x3))")
  let x3a = [await marksOf(A1, occurrence: 0), await marksOf(A1, occurrence: 1), await marksOf(A1, occurrence: 2)]
  check(x3a == [[0], [1], [2]], "A2 (3) and the A1 copies keep their own (\(x3a))")
  await open(app.text)
  let x3r = [await marksOf(A2, occurrence: 0), await marksOf(A2, occurrence: 1)]
  check(x3r == [[0], []], "A2 (3) after reopening: still (\(x3r))")
  await villanelleMarked()
  await show(A1, occurrence: 2)
  b.clearShownMarks()
  await wait("stanza 4 cleared") { b.shownMarkCount == 0 }
  await open(app.text)
  replace(A1, occurrence: 0, with: Rx)
  let x4 = [await marksOf(A1, occurrence: 0), await marksOf(A1, occurrence: 1), await marksOf(Rx)]
  check(x4 == [[1], [], []], "A2 (4) stanza 4 cleared, reopened, top A1 edited: stanza 4's A1 stays clear (\(x4))")
  await open(app.text)
  let x4r = [await marksOf(A1, occurrence: 0), await marksOf(A1, occurrence: 1)]
  check(x4r == [[1], []], "A2 (4) after reopening: still (\(x4r))")

  let st = "x one\n\(R)\nx two\n"
  let three = st + "\n" + st + "\n" + st
  func threeMarked() async {
    await fresh(three)
    await markLine(R, occurrence: 0, syllable: 0); await markLine(R, occurrence: 1, syllable: 1); await markLine(R, occurrence: 2, syllable: 2)
  }
  await threeMarked()
  replace(R, occurrence: 1, with: Rx)
  replace("x one", occurrence: 2, with: "y one")
  replace("x two", occurrence: 2, with: "y two")
  let x5 = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1)]
  check(x5 == [[0], [2]], "A2 (5) middle R edited, then both neighbours of the third R changed: the third R keeps its own (\(x5))")
  await open(app.text)
  let x5r = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1)]
  check(x5r == [[0], [2]], "A2 (5) after reopening: still (\(x5r))")
  await threeMarked()
  replace(R, occurrence: 1, with: Rx)
  let third = rangeOf("x one", occurrence: 2)
  edit(NSRange(location: third.location, length: NSMaxRange(rangeOf("x two", occurrence: 2)) - third.location), "y one\n\(R)\ny two")
  let x5b = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1)]
  check(x5b[0] == [0] && x5b[1] != [1], "A2 (5) the same, the third stanza pasted over in one go: never the middle copy's mark (\(x5b))")
  await open(app.text)
  let x5br = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1)]
  check(x5br[0] == [0] && x5br[1] != [1], "A2 (5) after reopening: still (\(x5br))")

  print("Review-4 follow-up, A3: twins side by side, one retyped keystroke by keystroke")
  let twins = "Above it all the sky is wide,\n\(R)\n\(R)\nBelow it all the river runs.\n"
  await fresh(twins)
  await markLine(R, occurrence: 0, syllable: 0); await markLine(R, occurrence: 1, syllable: 2)
  let tw0 = [await marksOf(R, occurrence: 0), await marksOf(R, occurrence: 1)]
  check(tw0 == [[0], [2]], "A3 set up: tag 1 on the first twin, tag 2 on the second (\(tw0))")
  let first = rangeOf(R, occurrence: 0)
  backspaces(first.length, at: NSMaxRange(first))
  await pause(400)   // the panel catches up while the line is empty (a stanza break for a moment)
  typeText("A brand new line of verse,", at: first.location)
  let tw1 = [await marksOf(R), await marksOf("A brand new line of verse,")]
  check(tw1 == [[2], []], "A3 the first twin emptied and retyped key by key: the second twin keeps tag 2, the new line none (\(tw1))")
  await open(app.text)
  let tw2 = [await marksOf(R), await marksOf("A brand new line of verse,")]
  check(tw2 == [[2], []], "A3 after reopening: still (\(tw2))")

  print("Review-4 follow-up, B: meter choices")
  let ana = BeatChoice.meter(Meter(.anapestic, feet: 4)), iam = BeatChoice.meter(Meter(.iambic, feet: 4))
  let chorusLine = "Sing it loud and sing it clear"
  let song0 = "# Verse\n\nWalking down the road alone\n\n# Chorus\n\n\(chorusLine)\n\n# Verse\n\nBeta line here\n\n# Chorus\n\n\(chorusLine)\n"
  await open(song0)
  await show(chorusLine); b.choose(iam)
  await show("Beta line here"); b.choose(ana)
  replace("Beta line here", with: "Beta line here, revised")
  await show("Beta line here, revised"); await pause(1500)
  pasteDiff(app.text.replacingOccurrences(of: "# Verse\n\nBeta", with: "# Verse\n\nGamma line here\n\n# Verse\n\nBeta"))
  let bb1 = [await choiceAt("Beta line here, revised"), await choiceAt("Gamma line here"), await choiceAt(chorusLine)]
  check(bb1 == ["Verse#3:anapestic 4", "Verse#2:none", "Chorus:iambic 4"],
        "B1 two identical choruses with a choice: the revised verse keeps anapestic, the new verse has none (\(bb1))")
  await open(app.text)
  check(app.db!.beatChoices(doc: doc) == ["Verse\u{1F}3": "anapestic 4", "Chorus": "iambic 4"],
        "B1 after reopening (\(app.db!.beatChoices(doc: doc)))")
  let t20 = "# Spring\n\nSpring is here again\n\n# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n"
  await open(t20)
  await show("Spring is here again"); b.choose(iam)
  await show("Beta line here"); b.choose(ana)
  replace("# Spring", with: "# Summer"); await show("Beta line here")
  replace("Beta line here", with: "Beta line here, revised"); await show("Beta line here, revised"); await pause(1500)
  pasteDiff(app.text.replacingOccurrences(of: "# Untitled\n\nBeta", with: "# Untitled\n\nGamma line here\n\n# Untitled\n\nBeta"))
  let bb2 = [await choiceAt("Beta line here, revised"), await choiceAt("Gamma line here"), await choiceAt("Spring is here again")]
  check(bb2 == ["Untitled#3:anapestic 4", "Untitled#2:none", "Summer:none"],
        "B2 after a heading with a choice was renamed: the revised poem keeps anapestic, the new one none (\(bb2))")
  await open(app.text)
  check(app.db!.beatChoices(doc: doc) == ["Untitled\u{1F}3": "anapestic 4"], "B2 after reopening (\(app.db!.beatChoices(doc: doc)))")
  await open("# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n")
  await show("Beta line here"); b.choose(ana)
  edit(NSRange(location: 0, length: (app.text as NSString).length),
       "# Untitled\n\nAlpha line here\n\n# Untitled\n\nGamma line here\n\n# Untitled\n\nBeta line here, revised\n")
  let bb5 = [await choiceAt("Gamma line here"), await choiceAt("Beta line here, revised")]
  check(bb5[0] == "Untitled#2:none", "B5 one edit revises the first line and adds a same-named poem above: the new poem never gets the choice (\(bb5))")
  await open(app.text)
  check(app.db!.beatChoices(doc: doc)["Untitled\u{1F}2"] == nil, "B5 after reopening: not on the new poem (\(app.db!.beatChoices(doc: doc)))")

  print("Review-4 follow-up, D1: no false note between a click and the rescan")
  let fl = "The heaven of the flower and every power"
  await fresh(fl + "\n", ana)
  await show(fl)
  await wait("anapestic flower") { b.scans.first?.syllables.count == 11 }
  b.changeMark(.stressed, line: 0, syllable: sylls(b.scans[0], "power")[0])
  let d1 = b.hiddenMarksNote
  check(d1 == nil, "D1 straight after a click on a shown syllable, before the rescan: no note (\(d1 ?? "nil"))")
  await wait("rescan") { b.scans.first?.writerMarks.count == 1 }
  check(b.hiddenMarksNote == nil, "D1 after the rescan: no note")

  print("Review-4 follow-up: when an edit can't be followed; when the last marked line goes")
  let w1 = "The woods are lovely, dark and deep,", w2 = "But I have promises to keep,"
  await fresh("\(w1)\n\(w2)\n")
  await markLine(w2, syllable: 1)
  // An edit report that doesn't fit the text (it never should): the marks are read again from the database, not lost.
  b.textEdited(NSMutableString(string: app.text), editedRange: NSRange(location: 3, length: 9999), changeInLength: 0)
  b.textChanged()
  let lostAfter = await marksOf(w2)
  check(lostAfter == [1] && app.db!.stressMarks(doc: doc).count == 1,
        "an edit report that doesn't fit: the mark is read back from the database, not wiped (\(lostAfter))")
  replace("\(w2)\n", with: "")
  await wait("deletion stored") { app.db!.stressMarks(doc: doc).isEmpty }
  check(app.db!.stressMarks(doc: doc).isEmpty, "the only marked line deleted: a second later the database holds no mark for it")
}
