// Review-5 follow-up (2026-12-04): the repros from the round-4b re-check, as checks on the real BeatModel. Edits reach
// the model the way the editor sends them (`edit`, `pasteDiff` in review5.swift). "Another program" means the text
// is written to the file and the file opened again (`open`), with no edit reported.
import AppKit
import MarginaliaKit

@MainActor func review6() async {
  let ana = BeatChoice.meter(Meter(.anapestic, feet: 4))
  let u0 = "# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n"

  print("\nReview 5, item 4: meter choices follow the editor's edits with the panel closed too")
  // B-P1: a same-named poem pasted between the chosen heading and its first line, panel closed.
  await open(u0)
  await show("Beta line here"); b.choose(ana)
  b.shown = false
  pasteDiff(app.text.replacingOccurrences(of: "# Untitled\n\nBeta", with: "# Untitled\n\nGamma line here\n\n# Untitled\n\nBeta"))
  await wait("stored a second later, panel closed") { app.db!.beatChoices(doc: doc) == ["Untitled\u{1F}3": "anapestic 4"] }
  check(app.db!.beatChoices(doc: doc) == ["Untitled\u{1F}3": "anapestic 4"],
        "B-P1 panel closed, a poem of the same name pasted in: the choice is stored under its own poem, now the third (\(app.db!.beatChoices(doc: doc)))")
  b.shown = true
  let p1 = [await choiceAt("Beta line here"), await choiceAt("Gamma line here")]
  check(p1 == ["Untitled#3:anapestic 4", "Untitled#2:none"], "B-P1 panel opened again: its own poem has it, the new one none (\(p1))")

  // B-P1b: the first line revised with the panel closed: the stored first line follows.
  await open(u0)
  await show("Beta line here"); b.choose(ana)
  b.shown = false
  replace("Beta line here", with: "Beta line here, revised")
  await wait("revised first line stored") { app.db!.beatChoiceRows(doc: doc)["Untitled\u{1F}2"]?.opening == "beta line here revised" }
  check(app.db!.beatChoiceRows(doc: doc)["Untitled\u{1F}2"]?.opening == "beta line here revised",
        "B-P1b panel closed, the poem's first line revised: the choice stays, stored with the new first line")
  await open(app.text)
  b.shown = true
  let p1b = await choiceAt("Beta line here, revised")
  check(p1b == "Untitled#2:anapestic 4", "B-P1b opened again: still on its poem (\(p1b))")

  // B-P1c: the file left (or opened again) within the second after an edit: what is stored is worked out for the
  // edited text first, never from before the edit.
  await open(u0)
  await show("Beta line here"); b.choose(ana)
  b.shown = false
  pasteDiff("# Untitled\n\nA new poem on top\n\n" + app.text)
  await open(app.text)   // at once: the second hasn't passed
  check(app.db!.beatChoices(doc: doc) == ["Untitled\u{1F}3": "anapestic 4"],
        "B-P1c reopened at once after a poem of the same name was added above: stored under its own poem (\(app.db!.beatChoices(doc: doc)))")
  b.shown = true
  let p1c = [await choiceAt("Beta line here"), await choiceAt("Alpha line here"), await choiceAt("A new poem on top")]
  check(p1c == ["Untitled#3:anapestic 4", "Untitled#2:none", "Untitled:none"], "B-P1c and shown there only (\(p1c))")

  // B-P7/B-P8: the heading changed, then the file opened again at once: the choice is gone, and never comes back.
  await open(u0)
  await show("Beta line here"); b.choose(ana)
  b.shown = false
  replace("# Untitled\n\nBeta", with: "# Other\n\nBeta")
  pasteDiff(app.text.replacingOccurrences(of: "# Other", with: "# Untitled"))
  await open(app.text)
  check(app.db!.beatChoices(doc: doc).isEmpty,
        "B-P7 a heading renamed and renamed back, then reopened at once: the choice was lost, not brought back (\(app.db!.beatChoices(doc: doc)))")
  b.shown = true

  // B-P6: in another program, a poem of the same name with the same first line added: which one was chosen can't be
  // told, so the choice is dropped.
  await open(u0)
  await show("Beta line here"); b.choose(ana)
  await open(u0 + "\n# Untitled\n\nBeta line here\n")
  let p6 = [await choiceAt("Beta line here", occurrence: 0), await choiceAt("Beta line here", occurrence: 1)]
  check(p6 == ["Untitled#2:none", "Untitled#3:none"] && app.db!.beatChoices(doc: doc).isEmpty,
        "B-P6 the chosen first line now on two poems of the name: dropped (\(p6), \(app.db!.beatChoices(doc: doc)))")
  await open(u0)
  await show("Beta line here"); b.choose(ana)
  await open("# Untitled\n\nBeta line here\n\n" + u0)
  let p6b = [await choiceAt("Beta line here", occurrence: 0), await choiceAt("Beta line here", occurrence: 1)]
  check(p6b == ["Untitled:none", "Untitled#3:none"], "B-P6 the same with the copy added on top: dropped (\(p6b))")
  await open(u0)
  await show("Beta line here"); b.choose(ana)
  await open("# Untitled\n\nNew on top\n\n" + u0)
  let p6c = [await choiceAt("Beta line here"), await choiceAt("New on top")]
  check(p6c == ["Untitled#3:anapestic 4", "Untitled:none"], "control: a poem with another first line added on top: kept by its first line (\(p6c))")

  print("Review 5, item 1: marks after a change made in another program")
  let A = "Do not go gentle into that good night,"
  let s1 = "Old age should burn and rave at close of day;", s2 = "Good men, the last wave by, crying how bright"
  let s3 = "Wild men who caught and sang the sun in flight,"
  let far = "And far from here a quiet line."
  let three = "\(A)\n\(s1)\n\(far)\n\n\(s2)\n\(A)\n\n\(s3)\n\(A)\n"
  func marked() async {
    app.db!.clearStressMarks(doc: doc)
    await fresh(three)
    for k in 0..<3 { await markLine(A, occurrence: k, syllable: k) }
  }
  await marked()
  let o0 = [await marksOf(A, occurrence: 0), await marksOf(A, occurrence: 1), await marksOf(A, occurrence: 2)]
  check(o0 == [[0], [1], [2]], "set up: three copies of a refrain, each with its own mark (\(o0))")
  await open(three.replacingOccurrences(of: "\(s2)\n\(A)\n\n", with: ""))
  let o1 = [await marksOf(A, occurrence: 0), await marksOf(A, occurrence: 1)]
  check(o1 == [[], []], "O1 the middle stanza deleted in another program: copies 3 → 2, so every mark on the refrain is dropped (\(o1))")
  await marked()
  await open(three.replacingOccurrences(of: s1, with: "Old age should rage at close of day;"))
  let o2 = [await marksOf(A, occurrence: 0), await marksOf(A, occurrence: 1), await marksOf(A, occurrence: 2)]
  check(o2 == [[], [], []],
        "O2 the line under the first copy changed in another program: that copy can't be told apart by its neighbours, so every mark on the refrain is dropped, none shows on another copy (\(o2))")
  await marked()
  await open(three.replacingOccurrences(of: "\(s3)\n\(A)\n", with: "\(s3)\n\(A)\n\n\(s1)\n\(A)\n"))
  let o3 = [await marksOf(A, occurrence: 0), await marksOf(A, occurrence: 1), await marksOf(A, occurrence: 2), await marksOf(A, occurrence: 3)]
  check(o3 == [[], [], [], []], "O3 a copy with the same neighbours as the first added in another program: copies 3 → 4, all dropped (\(o3))")
  await marked()
  await open(three.replacingOccurrences(of: far, with: "And far from here a changed line."))
  let o4 = [await marksOf(A, occurrence: 0), await marksOf(A, occurrence: 1), await marksOf(A, occurrence: 2)]
  check(o4 == [[0], [1], [2]], "control: a line next to no copy changed in another program: each copy keeps its own (\(o4))")

  print("Review 5, item 3: a line broken with <br>, and a comment opened above it")
  /// The marks on the `n`th line with text `s`, the cursor first put on line `v` (a line that shows; the empty last
  /// line here can be inside an open comment, so `show` can't use it).
  func marksVia(_ v: String, _ s: String, occurrence n: Int) async -> [Int] {
    b.selectionChanged(at(v))
    await wait("cursor on \(v)") { b.passage.map { p in p.caretLine.map { p.lines[$0] == v } == true } == true && (b.choice == nil || b.scans.count == b.passage?.lines.count) }
    b.selectionChanged(at(s, occurrence: n))
    await wait("cursor on \(s) (\(n))") {
      b.passage.map { p in p.caretLine.map { p.lines[$0] == s } == true } == true && (b.choice == nil || b.scans.count == b.passage?.lines.count)
    }
    await meterAgain()
    guard let p = b.passage, let k = p.caretLine, b.scans.indices.contains(k) else { return [-1] }
    return b.scans[k].writerMarks
  }
  let brText = "top\nT<br>T %% T\nend %% tail\n"
  app.db!.clearStressMarks(doc: doc)
  await fresh(brText)
  await markLine("T", occurrence: 0, syllable: 0)
  check(await marksVia("top", "T", occurrence: 0) == [0], "set up: the mark on the first T of 'T<br>T %% T'")
  edit(NSRange(location: 0, length: 0), "%%\n")
  let brHidden = await marksVia("end", "T", occurrence: 2)
  check(brHidden == [], "'%%' typed on a new line at the top: the line's other part now shows (the third T), with no mark (\(brHidden))")
  edit(NSRange(location: 0, length: 3), "")
  let brBack = await marksVia("top", "T", occurrence: 0)
  check(brBack == [0], "the comment taken out again: the mark is back on the first T (\(brBack))")
  edit(NSRange(location: 0, length: 0), "%%\n")
  await open(app.text)
  let brHidden2 = await marksVia("end", "T", occurrence: 2)
  check(brHidden2 == [], "'%%' typed again and the file opened again: still no mark on the third T (\(brHidden2))")
  let brOther = app.db!.stressMarks(doc: doc).keys.map(\.text)
  check(brOther.allSatisfy { $0 == "T" }, "and nothing stored under another line (\(brOther))")
  app.db!.clearStressMarks(doc: doc)
}
