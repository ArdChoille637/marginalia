import Foundation
import MarginaliaKit

/// The fifth beat view review (2026-12-04), at the MarginaliaKit level. The re-check of review 4's follow-up found:
/// 1. reopening after a change made in another program could move a mark to a new copy of its line (O1 to O6: a chorus
///    added at the end of a song, a stanza that starts the same way added on top, a third copy beside a pair);
/// 2. the docs claimed more than that held (fixed in the docs; nothing to run);
/// 3. a comment opened above a line broken with `<br>` could show its marks on another part of the line;
/// 4. meter choices kept up with edits only while the panel was open, so with it closed (or in a 150 ms race with it
///    open) a choice could land on a new poem of the same name when the file was opened again;
/// 5. opening a 2,000-line poem with 200 marks took about 71 ms on the main thread (the text was read twice).
/// Every repro is here. The model-level side (the real BeatModel, the panel closed, the race, the timing the checker
/// used) is in research/probes/beat-view-app/writer-marks/ (review6.swift and timing/).
func beatReview5Checks() throws {
  print("Beat view: fifth review (strict placement on reopen; meter choices follow edits; one reading on open)")

  // 1. Reopening after a change made in another program.
  func mk(_ id: Int) -> WriterStress { WriterStress(stressed: true, word: id, part: 0, of: 1) }
  /// Marks verse line `i` (by its place among the verse lines) with tag `id`, as the panel does.
  func marked(_ text: String, _ which: [Int: Int]) -> BeatMarkedLines {
    let d = BeatDocument(text), v = d.verseLineRefs
    var m = BeatMarkedLines()
    for (i, id) in which {
      m.set([mk(id)], at: v[i].ref, text: d.key(at: v[i].ref)!, anchor: v[i].anchor, layout: d.layoutKey, copies: d.copies(ofText: v[i].text))
    }
    return m
  }
  /// The tags on show in `text`, by verse line.
  func shown(_ m: BeatMarkedLines, _ text: String) -> [Int: Int] {
    let d = BeatDocument(text)
    var out: [Int: Int] = [:]
    for (i, v) in d.verseLineRefs.enumerated() { if let w = m.marks(at: v.ref, text: d.key(at: v.ref)!)?.first?.word { out[i] = w } }
    return out
  }
  /// Marked in `t1`, stored (the stored forms brought up to date), changed in another program to `t2`, opened.
  func reopened(_ t1: String, _ which: [Int: Int], _ t2: String) -> [Int: Int] {
    var m = marked(t1, which)
    m.reanchor(BeatDocument(t1))
    return shown(BeatMarkedLines(placing: m.stored, in: BeatDocument(t2)), t2)
  }
  let o1 = reopened("v one\nchorus B\nchorus R\n", [2: 7], "v one\nchorus B\nchorus R\n\nv two\nchorus B\nchorus R\n")
  check(o1.isEmpty, "R5-1 O1: a verse and chorus added at the end in another program: the chorus line's mark is dropped, never shown on the new copy (\(o1))")
  let o2 = reopened("R line\nx line\n", [0: 5], "R line\nx line\n\nR line\nx line\n")
  check(o2.isEmpty, "R5-1 O2: a stanza that starts the same way added (review 4's case (a), in another program): dropped, not moved (\(o2))")
  let ch = "C one\nC two\nC three\nC four\n", song = "V1 a\nV1 b\n\n" + ch + "\nV2 a\nV2 b\n\n" + ch
  let o3 = reopened(song, [11: 9], song + "\nV3 a\nV3 b\n\n" + ch)
  check(o3.isEmpty, "R5-1 O3: a song's last chorus line marked, a verse and chorus added after it: dropped, not moved to the new chorus (\(o3))")
  let o4 = reopened(song, [2: 3], ch + "\n" + song)
  check(o4.isEmpty, "R5-1 O4: a chorus added on top: the first chorus's marks are dropped (\(o4))")
  let o5 = reopened("R\nR\n", [1: 4], "R\nR\nR\n"), o6 = reopened("R\nR\n", [0: 4], "R\nR\nR\n")
  check(o5.isEmpty && o6.isEmpty, "R5-1 O5, O6: a third identical line added beside a pair (below or on top): dropped, not moved (\(o5), \(o6))")
  let o7 = reopened("only line\n", [0: 2], "only line\n\nonly line\n")
  check(o7.isEmpty, "R5-1 O7: a line that was on its own copied in another program: dropped (\(o7))")
  let o8 = reopened("a\nb\nR\n", [2: 1], "z\nb\nR\n\na\nb\nQ\n")
  check(o8.isEmpty, "R5-1 O8 (review 6): a line on its own whose neighbour below changed: dropped (the old a-b-R stanza now ends in Q; the R on show may be a new line) (\(o8))")
  // What is still put back.
  let R = "Do not go gentle into that good night,", A2 = "Rage, rage against the dying of the light."
  let vil = "\(R)\nOld age should burn and rave at close of day;\n\(A2)\n\nGood men, the last wave by, crying how bright\nTheir frail deeds might have danced in a green bay,\n\(R)\n\nWild men who caught and sang the sun in flight,\nAnd learn, too late, they grieved it on its way,\n\(A2)\n"
  let all = [0: 1, 2: 2, 5: 3, 8: 4]
  check(reopened(vil, all, vil) == all, "R5-1 nothing changed: every mark back on its own copy (the stored layout fits)")
  let vilx = vil + "\nA closing stanza here,\nwith a middle line,\nand an ending line.\n"
  let far = vilx.replacingOccurrences(of: "with a middle line", with: "with a changed middle line")
  check(reopened(vilx, all, far) == all,
        "R5-1 a line changed in another program that is no refrain's neighbour: every refrain copy keeps its own mark")
  check(reopened(vil, all, vil.replacingOccurrences(of: "in a green bay,", with: "in a green bay, once,")) == [2: 2, 8: 4],
        "R5-1 a line above one copy of R changed: every R mark is dropped (all or none for a repeated line); A2 keeps its own")
  check(reopened(vil, all, "A new first line\n" + vil) == [3: 2, 9: 4],
        "R5-1 a line added above the top copy of R: the R copies can't all be told apart as stored, so R's marks are dropped; A2 keeps its own")
  var mixed = marked(vilx, [0: 1, 5: 3])
  mixed.reanchor(BeatDocument(vilx))
  var stale = mixed.stored
  let r5 = stale.keys.first { $0.text == R && $0.copy == 1 }!
  stale[r5]!.layout = ""   // one copy's stored form couldn't be worked out last time
  check(shown(BeatMarkedLines(placing: mixed.stored, in: BeatDocument(far)), far) == [0: 1, 5: 3], "R5-1 (control) both R copies stored at once: back after the far change")
  let changedVil = far
  check(shown(BeatMarkedLines(placing: stale, in: BeatDocument(changedVil)), changedVil).isEmpty,
        "R5-1 copies of a line stored at different times (one stored form out of date): after a change, all of that line's marks are dropped")
  check(shown(BeatMarkedLines(placing: stale, in: BeatDocument(vilx)), vilx) == [0: 1],
        "R5-1 the same with nothing changed: the copy stored with this layout comes back; the out-of-date one is dropped")
  var noCount = stale
  for k in noCount.keys { noCount[k]!.layout = "2:x"; noCount[k]!.copies = 0 }
  check(BeatMarkedLines(placing: noCount, in: BeatDocument(changedVil)).isEmpty,
        "R5-1 a stored line with no count of copies (0) is never placed after a change")

  // 3. A line broken with <br>: a comment opened above changes which of its parts show.
  var br = Pad5("top\nT<br>T %% T\nend %% tail\n")
  br.mark(BeatDocument(br.text as String).verseLineRefs[1].ref, tag: 1)
  check(br.shown() == [1: 1], "R5-3 set up: the mark on the first T of 'T<br>T %% T'")
  br.edit(NSRange(location: 0, length: 0), "%%\n")
  check(br.shown().isEmpty, "R5-3 '%%' typed on a new line at the top: the line's parts change, so its mark no longer shows (never on the third T) (\(br.shown()))")
  br.edit(NSRange(location: 0, length: 3), "")
  check(br.shown() == [1: 1], "R5-3 the comment taken out again: the mark shows again on the first T")
  var tt = Pad5("x\nT %% T\n%% end\n")
  tt.mark(BeatDocument(tt.text as String).verseLineRefs[1].ref, tag: 2)
  tt.edit(NSRange(location: 0, length: 0), "%%\n")
  check(tt.shown().isEmpty, "R5-3 'T %% T' with a comment opened above: the same text shows ('T'), but from the other side of the comment: no mark (\(tt.shown()))")
  check(BeatDocument("a\nb <!-- c\nd\n").key(at: BeatDocument("a\nb <!-- c\nd\n").verseLineRefs[0].ref) == "a",
        "R5-3 a line not inside a comment is kept by its text alone (nothing changes for the usual line)")

  // The faster reading of the text gives what it gave before (markup, character references, odd spaces, comments).
  let tricky = "# T\n\nA [[note|shown]] and [link](u) here\nTab\there  and  two  spaces\nAn &amp; and&nbsp;a no-break\nNot ≮!-- a comment\nkeep %% hidden %% this\n<i>tags</i> &eacute;t&eacute;\nplain line, nothing at all\n"
  check(BeatDocument(tricky).verseLineRefs.map(\.text) == ["A shown and link here", "Tab\there and two spaces", "An & and a no-break",
                                                         "Not ≮!-- a comment", "keep this", "tags été", "plain line, nothing at all"],
        "R5-5 the faster reading of a line gives the same text as before: \(BeatDocument(tricky).verseLineRefs.map(\.text))")

  // 4. Meter choices follow the editor's edits (with the panel closed too: the edit hook doesn't depend on it).
  let u0 = "# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n"
  let ana = BeatChoice.meter(Meter(.anapestic, feet: 4))
  var p1 = ChoicePad(u0); p1.choose(ana, "Untitled\u{1F}2")
  p1.replace("Beta line here", with: "Beta line here, revised")
  p1.insert("# Untitled\n\nGamma line here\n\n", before: "# Untitled\n\nBeta")
  check(p1.keys() == ["Untitled\u{1F}3": "anapestic 4"],
        "R5-4 B-P1 (panel closed): the first line revised, then a same-named poem added between: the choice stays on the revised poem, never the new one (\(p1.keys()))")
  check(openedChoices(p1.text as String, p1.rows()) == ["Untitled\u{1F}3": "anapestic 4"],
        "R5-4 B-P1 then the file switched away and back, or the app quit and relaunched (B-P1c): still on the revised poem")
  var p1r = ChoicePad(u0); p1r.choose(ana, "Untitled\u{1F}2")
  p1r.replace("Beta line here", with: "Beta line here, revised")
  p1r.replace("# Untitled\n\nBeta", with: "# Untitled\n\nGamma line here\n\n# Untitled\n\nBeta")
  check(p1r.keys().isEmpty && openedChoices(p1r.text as String, p1r.rows()).isEmpty,
        "R5-4 B-P1 as the checker's probe sends it (one replace that rewrites the heading line too): the choice is dropped, never on the new poem")
  let u2 = "# Untitled\n\nAlpha line here\n\n# Untitled\n\nGamma line here\n\n# Untitled\n\nBeta line here, revised\n"
  check(openedChoices(u2, storedChoices(u0, ["Untitled\u{1F}2": "anapestic 4"])).isEmpty,
        "R5-4 the same two changes made in another program: the first line isn't found and the number of poems changed, so the choice is dropped")
  var p6 = ChoicePad(u0); p6.choose(ana, "Untitled\u{1F}2")
  p6.replace("# Untitled\n\nBeta line here\n", with: "# Untitled\n\nBeta line here\n\n# Untitled\n\nBeta line here, revised\n")
  check(p6.keys().isEmpty, "R5-4 B-P6 as the checker's probe sends it (the poem copied above itself and the original revised in one edit over its heading): dropped (\(p6.keys()))")
  let pasted = "# Untitled\n\nAlpha line here\n\n# Untitled\n\nBeta line here\n\n# Untitled\n\nBeta line here, revised\n"
  var p6t = ChoicePad(u0); p6t.choose(ana, "Untitled\u{1F}2")
  p6t.insert("# Untitled\n\nBeta line here\n\n", before: "# Untitled\n\nBeta")
  check(p6t.keys() == ["Untitled\u{1F}3": "anapestic 4"], "R5-4 B-P6 the copy pasted above the heading: the choice stays on the original")
  check(p6t.rows()["Untitled\u{1F}3"]?.opening == "", "R5-4 B-P6 while two poems of that name share the first line, it isn't stored as the poem's (it can't tell them apart)")
  let copied = p6t.text as String
  p6t.replace("Beta line here", 1, with: "Beta line here, revised")
  check(p6t.keys() == ["Untitled\u{1F}3": "anapestic 4"], "R5-4 B-P6 then the original's first line revised: still on the original")
  check(openedChoices(pasted,
                      storedChoices(copied, ["Untitled\u{1F}3": "anapestic 4"])) == ["Untitled\u{1F}3": "anapestic 4"],
        "R5-4 B-P6 the revision made in another program after the copy was stored: the first line was shared, so the choice goes by its place (no other poem changed)")
  check(openedChoices(pasted, storedChoices(u0, ["Untitled\u{1F}2": "anapestic 4"])) == ["Untitled\u{1F}2": "anapestic 4"],
        "R5-4 B-P6 the copy and the revision both made in another program, one-line poems: the stored first line is on exactly one poem and they share no line, so the choice goes to that poem, the copy (the stated limit, documented; review 6 drops it when the poems share a line)")
  let three = "# U\n\nalpha\n\n# U\n\nbeta\n\n# U\n\ngamma\n"
  check(openedChoices("# U\n\nalpha\n\n# U\n\ngamma\n\n# U\n\ndelta\n", storedChoices(three, ["U\u{1F}2": "plain"])).isEmpty,
        "R5-4 in another program the chosen poem deleted and another added (same number of poems): dropped, never on the poem now in its place")
  check(openedChoices("# U\n\nbeta\n\n# U\n\nbeta\n", storedChoices("# U\n\nalpha\n\n# U\n\nbeta\n", ["U\u{1F}2": "plain"])).isEmpty,
        "R5-4 the stored first line now on two poems: not unique, so not placed by it; another poem changed, so not by place either: dropped")
  check(openedChoices("# U\n\nalpha\n\n# U\n\nbeta, revised\n", storedChoices("# U\n\nalpha\n\n# U\n\nbeta\n", ["U\u{1F}2": "plain"])) == ["U\u{1F}2": "plain"],
        "R5-4 the chosen poem's own first line revised in another program, nothing else: kept by its place")
  check(openedChoices("# U\n\nbeta, revised\n\n# U\n\nalpha\n", storedChoices("# U\n\nalpha\n\n# U\n\nbeta\n", ["U\u{1F}2": "plain"])) == [:],
        "R5-4 the two poems swapped and the chosen one revised, in another program: dropped")
  check(openedChoices("# U\n\nx\n", ["U": AppDatabase.BeatChoiceRow(choice: "plain", opening: "", poems: "")]) == [:],
        "R5-4 a stored choice with no first line and no layout (made before review 5) is placed only if its first line matches: here dropped")
  var st = ChoicePad("Spring\n======\n\nFirst line of spring\n\n# Other\n\nx\n"); st.choose(.plain, "Spring")
  st.replace("======", with: "==========")
  check(st.keys() == ["Spring": "plain"], "R5-4 an underlined heading: the underline changed, the title kept: the choice stays")
  st.replace("Spring\n", with: "Summer\n")
  check(st.keys().isEmpty, "R5-4 an underlined heading's title changed: the choice goes")
  var nl = ChoicePad(u0); nl.choose(ana, "Untitled\u{1F}2")
  nl.insert("Gamma line here\n\n# Untitled\n\n", before: "Beta line here")
  check(nl.keys() == ["Untitled\u{1F}3": "anapestic 4"],
        "R5-4 a same-named poem pasted between the chosen heading and its first line: the choice follows its poem's own lines, the new poem has none (\(nl.keys()))")
  var nl2 = nl; nl2.choose(.plain, "Untitled\u{1F}2")
  check(nl2.keys() == ["Untitled\u{1F}2": "plain", "Untitled\u{1F}3": "anapestic 4"] && nl2.rows().count == 2,
        "R5-4 then a meter picked for the new poem: each keeps its own (\(nl2.keys()))")
  var nl3 = ChoicePad(u0); nl3.choose(ana, "Untitled\u{1F}2")
  nl3.insert("Gamma line here\n\n# Other\n\n", before: "Beta line here")
  check(nl3.keys().isEmpty, "R5-4 a poem with another name pasted there instead: the choice isn't shown (\(nl3.keys()))")
  var nl4 = ChoicePad(u0); nl4.choose(ana, "Untitled\u{1F}2")
  nl4.insert("Gamma line here\n\n# Untitled\n\nDelta\n", before: "Beta line here")
  check(nl4.keys().isEmpty, "R5-4 pasted so the old first line is no longer a first line: the choice isn't shown (\(nl4.keys()))")
  nl.edit(nl.range("Gamma line here\n\n# Untitled\n\n"), "")
  check(nl.keys() == ["Untitled\u{1F}2": "anapestic 4"], "R5-4 and taken out again: shown again on its own poem")
  var del = ChoicePad(u0); del.choose(ana, "Untitled\u{1F}2")
  del.edit(NSRange(location: del.range("Beta line here").location, length: ("Beta line here\n" as NSString).length), "")
  check(del.keys().isEmpty, "R5-4 the chosen poem's first line deleted with its line break: dropped (can't be told), never moved")
  var bad = ChoicePad(u0); bad.choose(ana, "Untitled\u{1F}2")
  check(!bad.chosen.edit(in: bad.text, editedRange: NSRange(location: 5, length: 9999), changeInLength: 0) && bad.chosen.poems.isEmpty,
        "R5-4 an edit report that doesn't fit the text: no poem's choice is kept (the model reads them again from the database)")

  // 5. Speed: one reading of a 2,000-line poem (the model reads it once on opening, and once when leaving it after an
  // edit). The model's own timing is in research/probes/beat-view-app/writer-marks/timing/.
  var big: [String] = ["# Untitled", ""], stanzas = 0
  while big.count < 2000 {
    for k in 0..<3 { big.append("Line \(stanzas) \(k) of a long poem with several words in it,") }
    big.append(stanzas % 2 == 0 ? R : A2); big.append(""); stanzas += 1
  }
  let bigText = big.joined(separator: "\n")
  var times: [Double] = []
  for _ in 0..<7 { let t0 = Date(); _ = BeatDocument(bigText).layoutKey; times.append(Date().timeIntervalSince(t0) * 1000) }
  times.sort()
  check(times[3] < 25, "R5-5 reading a \(big.count)-line poem once: \(String(format: "%.1f", times[3])) ms (middle of 7), under 25 (was about 35)")
}

/// A stand-in for the editor's text with the writer's marks on it, for the review-5 checks.
struct Pad5 {
  var text: NSMutableString
  var marks = BeatMarkedLines()
  init(_ t: String) { text = NSMutableString(string: t) }
  mutating func mark(_ ref: BeatLineRef, tag: Int) {
    let d = BeatDocument(text as String), v = d.verseLineRefs.first { $0.ref == ref }!
    marks.set([WriterStress(stressed: true, word: tag, part: 0, of: 1)], at: ref, text: d.key(at: ref)!, anchor: v.anchor, layout: d.layoutKey,
              copies: d.copies(ofText: v.text))
  }
  mutating func edit(_ r: NSRange, _ with: String) {
    text.replaceCharacters(in: r, with: with)
    let n = (with as NSString).length
    _ = marks.edit(in: text, editedRange: NSRange(location: r.location, length: n), changeInLength: n - r.length)
  }
  func shown() -> [Int: Int] {
    let d = BeatDocument(text as String)
    var out: [Int: Int] = [:]
    for (i, v) in d.verseLineRefs.enumerated() { if let w = marks.marks(at: v.ref, text: d.key(at: v.ref)!)?.first?.word { out[i] = w } }
    return out
  }
}

/// A stand-in for the editor's text with the writer's meter choices on it: edits reach the choices the way the editor
/// sends them (`BeatChosenPoems.edit`), whether the panel is open or not.
struct ChoicePad {
  var text: NSMutableString
  var chosen = BeatChosenPoems()
  init(_ t: String) { text = NSMutableString(string: t) }
  var doc: BeatDocument { BeatDocument(text as String) }
  mutating func choose(_ c: BeatChoice?, _ key: String) { let d = doc; chosen.set(c, for: d.section(key: key)!, in: d) }
  mutating func edit(_ r: NSRange, _ with: String) {
    text.replaceCharacters(in: r, with: with)
    let n = (with as NSString).length
    _ = chosen.edit(in: text, editedRange: NSRange(location: r.location, length: n), changeInLength: n - r.length)
  }
  func range(_ s: String, _ n: Int = 0) -> NSRange {
    var r = NSRange(location: NSNotFound, length: 0), from = 0
    for _ in 0...n { r = text.range(of: s, range: NSRange(location: from, length: text.length - from)); from = NSMaxRange(r) }
    return r
  }
  mutating func replace(_ s: String, _ n: Int = 0, with t: String) { edit(range(s, n), t) }
  mutating func insert(_ s: String, before t: String) { edit(NSRange(location: range(t).location, length: 0), s) }
  mutating func insert(_ s: String, at loc: Int) { edit(NSRange(location: loc, length: 0), s) }
  /// The choices on show, by section key now.
  func keys() -> [String: String] { chosen.choices(in: doc).mapValues(\.storageKey) }
  /// What the database would hold now.
  func rows() -> [String: AppDatabase.BeatChoiceRow] { var c = chosen; let d = doc; c.settle(in: d); return c.rows(in: d) }
}

/// The rows the database holds for `text` with choices `c` (by section key, as storage keys).
func storedChoices(_ text: String, _ c: [String: String]) -> [String: AppDatabase.BeatChoiceRow] {
  var p = ChoicePad(text)
  for (k, v) in c { p.choose(BeatChoice(storageKey: v), k) }
  return p.rows()
}

/// `rows` put back on `text` when it is opened (`BeatChosenPoems(placing:in:)`), by section key, as storage keys.
func openedChoices(_ text: String, _ rows: [String: AppDatabase.BeatChoiceRow]) -> [String: String] {
  let d = BeatDocument(text)
  return BeatChosenPoems(placing: rows, in: d).choices(in: d).mapValues(\.storageKey)
}
