import Foundation
import MarginaliaKit

/// The sixth beat view review (2026-12-04), at the MarginaliaKit level. The checkers of the review-5 fixes found:
/// 1. the meter choice for the lines above the first heading (or for a document with no headings) followed no edits and
///    its stored first line was never checked, so it showed on a new poem typed or pasted there (T1, T1b, T1c, T1e);
/// 2. two poems with the same heading and the same first line, swapped in another program: the choice went to the
///    other one (T2, T2-punct, T2-80), since only the other poems' first lines were stored;
/// 3. the docs claimed a mark never lands on a line the writer didn't mark, but the one-copy rule and the neighbour
///    rule let it (T6: an old version uncommented in another program; K1: two verses' first lines swapped);
/// 4. (minor) a poem copied above itself in another program and the original's first line revised: the choice went to
///    the copy (B-P6-outside);
/// 5. reading a document was fast only when all of it was plain ASCII: one ’ anywhere made it three times slower.
/// The model-level side (the real BeatModel and its timing) is in research/probes/beat-view-app/writer-marks/
/// (review7.swift and timing/).
func beatReview6Checks() throws {
  print("Beat view: sixth review (the top choice follows edits; stricter placement on reopen; fast reading of any text)")
  let iamb = BeatChoice.meter(Meter(.iambic, feet: 4)), ana = BeatChoice.meter(Meter(.anapestic, feet: 4))

  // 1. The choice for the lines above the first heading, or for a document with no headings.
  let roses = "Roses are red and the morning is new,\nViolets wait in the cold of the dew.\n"
  var t1 = ChoicePad(roses); t1.choose(iamb, "")
  t1.typeChars("# Roses\n\n", at: 0)
  check(t1.keys().isEmpty, "R6-1 T1: a heading typed above a whole-document choice's poem: the choice no longer shows (\(t1.keys()))")
  t1.typeChars("A brand new haiku sits on top\n\n", at: 0)
  check(t1.keys().isEmpty && t1.rows().isEmpty,
        "R6-1 T1: then a new poem typed above the heading: it never gets the choice, and nothing is stored (\(t1.keys()))")
  var t1b = ChoicePad("Intro line is here\n\n# Poem\n\nAlpha line one is here\n"); t1b.choose(iamb, "")
  t1b.replace("Intro line is here\n\n", with: "")
  t1b.typeChars("Brand new opening\n\n", at: 0)
  check(t1b.keys().isEmpty && t1b.rows().isEmpty, "R6-1 T1b: the intro deleted and a new one typed: the new one has no choice (\(t1b.keys()))")
  let topStored = storedChoices(roses, ["": "iambic 4"])
  check(topStored[""]?.opening == "roses are red and the morning is new", "R6-1 the top choice is stored with its first line")
  check(openedChoices("A brand new haiku sits on top\n\n# Roses\n\n" + roses, topStored).isEmpty,
        "R6-1 T1c: the same change made in another program: the stored first line isn't the first line above the heading: dropped")
  let epi = "An epigraph line that opens it all,\n\n# Poem\n\nBody of the poem.\n"
  let epiStored = storedChoices(epi, ["": "plain"])
  check(openedChoices(epi.replacingOccurrences(of: "An epigraph line that opens it all,", with: "A different epigraph, by someone else,"), epiStored).isEmpty,
        "R6-1 T1e: the epigraph replaced in another program: its choice is dropped")
  check(openedChoices(epi, epiStored) == ["": "plain"], "R6-1 T1e (control): nothing changed: the epigraph keeps its choice")
  check(openedChoices(epi.replacingOccurrences(of: "opens it all,", with: "Opens it all!"), epiStored) == ["": "plain"],
        "R6-1 the epigraph's first line changed only in case and punctuation: the same words, so kept")
  var rev = ChoicePad(roses); rev.choose(iamb, "")
  rev.typeChars(" bright", at: rev.range(" new,").location)
  check(rev.keys() == ["": "iambic 4"] && rev.rows()[""]?.opening == "roses are red and the morning is bright new",
        "R6-1 the top first line revised by typing in it: the choice stays, stored with the new line (\(rev.keys()))")
  rev.typeChars("\n\n", at: 0)   // Return twice at the start of the first line, then the new stanza typed above it
  rev.typeChars("A second stanza\nadded above", at: 0)
  check(rev.keys() == ["": "iambic 4"],
        "R6-1 a stanza typed above in a document with no headings: still the same document, so its choice stays (\(rev.keys()))")
  check(rev.rows()[""]?.opening == "a second stanza", "R6-1 and the new first line is stored with it")
  var del = ChoicePad(roses); del.choose(iamb, "")
  del.edit(NSRange(location: 0, length: del.text.length), "")
  check(del.keys().isEmpty, "R6-1 the whole text cleared: the choice goes")
  del.typeChars("Something new\n", at: 0)
  check(del.keys().isEmpty, "R6-1 and what is written next doesn't get it")
  var empty = ChoicePad(""); empty.choose(.plain, "")
  empty.typeChars("Written after the choice\n", at: 0)
  check(empty.keys() == ["": "plain"] && empty.rows()[""]?.opening == "written after the choice",
        "R6-1 a meter chosen for an empty document: it shows on the poem written next, and is stored with its first line")
  var emptyH = ChoicePad(""); emptyH.choose(.plain, "")
  emptyH.typeChars("# Title\n\nUnder a heading\n", at: 0)
  check(emptyH.keys().isEmpty, "R6-1 but not on a poem written under a heading (that is a poem of its own) (\(emptyH.keys()))")
  var merged = ChoicePad("Top line here\n\n# B\n\nB line here\n"); merged.choose(iamb, "")
  merged.edit(merged.range("Top line here"), "Top line here, revised\nand a second line")
  check(merged.keys().isEmpty, "R6-1 the top first line covered by an edit that adds a line: dropped (can't be told)")

  // 2. Same-named poems with the same first line (after case, punctuation and the 80-letter cut).
  func drafts(_ f1: String, _ f2: String, _ name: String = "Untitled") -> (String, String) {
    let d1 = "# \(name)\n\n\(f1)\nAnd draft one ends on this line here.\n", d2 = "# \(name)\n\n\(f2)\nBut draft two ends a different way.\n"
    return (d1 + "\n" + d2, d2 + "\n" + d1)
  }
  let long = "The river runs along the stone and on and on beyond the town and past the mill and over the weir"
  for (label, f1, f2) in [("T2", "The river runs along the stone,", "The river runs along the stone,"),
                          ("T2-punct", "The river runs along the stone,", "The River runs along the stone!"),
                          ("T2-80", long + " to the sea,", long + " to the hills,")] {
    let (before, swapped) = drafts(f1, f2)
    let s = storedChoices(before, ["Untitled": "anapestic 4"])
    check(openedChoices(before, s) == ["Untitled": "anapestic 4"], "R6-2 \(label) (control): nothing changed: draft one keeps its choice")
    check(openedChoices(swapped, s).isEmpty,
          "R6-2 \(label): the drafts swapped in another program: neither shows the choice (\(openedChoices(swapped, s)))")
  }
  let three = "# U\n\nalpha\nalpha two\n\n# U\n\nbeta\nbeta two\n\n# U\n\ngamma\ngamma two\n"
  let s3 = storedChoices(three, ["U\u{1F}2": "plain"])
  check(openedChoices(three.replacingOccurrences(of: "beta two", with: "beta two, revised"), s3) == ["U\u{1F}2": "plain"],
        "R6-2 the chosen poem's other lines revised in another program, its first line kept: kept by its place")
  check(openedChoices(three.replacingOccurrences(of: "beta\nbeta two", with: "zeta\nzeta two"), s3).isEmpty,
        "R6-2 the chosen poem's lines all replaced in another program, heading kept: dropped (a new poem under the old heading)")
  check(openedChoices(three.replacingOccurrences(of: "gamma two", with: "gamma two, revised"), s3) == ["U\u{1F}2": "plain"],
        "R6-2 another poem of that name revised: its first line still finds the chosen poem")
  var oldKey = s3; oldKey["U\u{1F}2"] = AppDatabase.BeatChoiceRow(choice: "plain", opening: "", poems: "3:abc")
  check(openedChoices(three, oldKey).isEmpty, "R6-2 a choice stored in review 5's shorter form with no first line: dropped, never guessed")

  // 4. A poem copied above itself in another program, the original's first line revised.
  let bp6 = "# U\n\nFirst line of the poem,\nBody of the poem.\n"
  let bp6s = storedChoices(bp6, ["U": "anapestic 4"])
  let bp6x = "# U\n\nFirst line of the poem,\nBody of the poem.\n\n# U\n\nFirst line of the poem, revised,\nBody of the poem.\n"
  check(openedChoices(bp6x, bp6s).isEmpty,
        "R6-4 B-P6-outside: the copy shares lines with the revised original, so which is the one chosen can't be told: dropped (\(openedChoices(bp6x, bp6s)))")
  check(openedChoices("# U\n\nA new poem\nall its own.\n\n" + bp6, bp6s) == ["U\u{1F}2": "anapestic 4"],
        "R6-4 (control) an unrelated poem of the same name added above: the chosen poem keeps its choice by its first line")

  // 3. Marks put back after a change in another program: a line, its neighbours and its place among its copies.
  func mk(_ id: Int) -> WriterStress { WriterStress(stressed: true, word: id, part: 0, of: 1) }
  func reopened(_ t1: String, _ which: [Int: Int], _ t2: String) -> [Int: Int] {
    let d = BeatDocument(t1), v = d.verseLineRefs
    var m = BeatMarkedLines()
    for (i, id) in which { m.set([mk(id)], at: v[i].ref, text: d.key(at: v[i].ref)!, anchor: v[i].anchor, layout: d.layoutKey, copies: d.copies(ofText: v[i].text)) }
    m.reanchor(d)
    let m2 = BeatMarkedLines(placing: m.stored, in: BeatDocument(t2)), d2 = BeatDocument(t2)
    var out: [Int: Int] = [:]
    for (i, x) in d2.verseLineRefs.enumerated() { if let w = m2.marks(at: x.ref, text: d2.key(at: x.ref)!)?.first?.word { out[i] = w } }
    return out
  }
  let t6a = "The woods are lovely, dark and deep,\nAnd miles to go before I sleep,\nThe end of the first version.\n\n<!--\nAn older version starts here,\nAnd miles to go before I sleep,\nThe end of the old version.\n-->\n"
  let t6b = "<!--\nThe woods are lovely, dark and deep,\nAnd miles to go before I sleep,\nThe end of the first version.\n-->\n\nAn older version starts here,\nAnd miles to go before I sleep,\nThe end of the old version.\n"
  check(reopened(t6a, [1: 1], t6b).isEmpty, "R6-3 T6: the marked version commented out and an old one uncommented in another program: no mark on the old line")
  let k1a = "Verse a\nChorus\nEnd\n\nVerse b\nChorus\nEnd\n"
  check(reopened(k1a, [1: 1], "Verse b\nChorus\nEnd\n\nVerse a\nChorus\nEnd\n").isEmpty,
        "R6-3 K1: two verses' first lines swapped in another program: the marked chorus copy didn't move, so the other never gets its mark")
  check(reopened(k1a, [1: 1], "Verse z\nChorus\nEnd\n\nVerse a\nChorus\nEnd\n").isEmpty, "R6-3 K1b: the verses renamed so the other copy has the old neighbours: dropped")
  check(reopened("x\nR\ny\n\np\nR\nq\n", [1: 1], "p\nR\nq\n\nx\nR\ny\n").isEmpty,
        "R6-3 K2: two stanzas sharing a line swapped: the copy is no longer the same copy from the top: dropped")
  check(reopened("a\nR\nb\n<!--\nc\nR\nd\n-->\n", [1: 1], "<!--\na\nR\nb\n-->\nc\nR\nd\n").isEmpty, "R6-3 K4: a commented copy swapped in: dropped")
  check(reopened("one\ntwo\nthree\n\nfour\nfive\n", [1: 1], "one\ntwo\nthree\n\nfour\nfive, changed\n") == [1: 1],
        "R6-3 (control) a line far from the marked one changed: the mark comes back")
  check(reopened("one\ntwo\nthree\n\nfour\nfive\n", [1: 1], "one, changed\ntwo\nthree\n\nfour\nfive\n").isEmpty,
        "R6-3 a line next to the marked one changed in another program: dropped (the rule is now the same for a line on its own)")
  check(reopened("one\ntwo\nthree\n\nfour\nfive\n", [1: 1], "zero\n\none\ntwo\nthree\n\nfour\nfive\n") == [2: 1],
        "R6-3 (control) a stanza added on top: the marked line, its neighbours and its place among its copies are the same: kept")

  // 5. Reading a 2,000-line poem: as fast with a ’ or — in it as without.
  let R = "Do not go gentle into that good night,", A2 = "Rage, rage against the dying of the light."
  func big(_ curly: Bool) -> String {
    var lines: [String] = ["# Untitled", ""], stanzas = 0
    while lines.count < 2000 {
      for k in 0..<3 {
        lines.append(curly && k == 0 ? "Line \(stanzas) \(k) of a long poem’s words — and several in it," : "Line \(stanzas) \(k) of a long poem with several words in it,")
      }
      lines.append(stanzas % 2 == 0 ? R : A2); lines.append(""); stanzas += 1
    }
    return lines.joined(separator: "\n")
  }
  func median(_ text: String) -> Double {
    var times: [Double] = []
    for _ in 0..<7 { let t0 = Date(); _ = BeatDocument(text).layoutKey; times.append(Date().timeIntervalSince(t0) * 1000) }
    return times.sorted()[3]
  }
  let plain = median(big(false)), curly = median(big(true))
  check(curly < 15 && plain < 15,
        "R6-5 reading a 2,000-line poem: \(String(format: "%.1f", plain)) ms plain ASCII, \(String(format: "%.1f", curly)) ms with a ’ and a — in every stanza (middle of 7; both under 15; before, 11 ms, and 35 ms with a single ’)")
  let bridged = NSString(string: big(true)) as String
  check(BeatDocument(bridged).layoutKey == BeatDocument(big(true)).layoutKey && BeatDocument(bridged).verseLineRefs.map(\.ref) == BeatDocument(big(true)).verseLineRefs.map(\.ref),
        "R6-5 the same text handed over as the editor hands it (an NSString) reads the same")
  let breaks = "a’\r\nb😀\rc\u{85}d\u{2028}e\u{2029}f\n"
  let refs = BeatDocument(breaks).verseLineRefs.map { "\($0.text)@\($0.ref.start)+\($0.ref.length)" }
  check(refs == ["a’@0+2", "b😀@4+3", "c@8+1", "d@10+1", "e@12+1", "f@14+1"],
        "R6-5 lines end where the editor ends them (CR LF, CR, U+0085, U+2028, U+2029, LF), counted in UTF-16: \(refs)")
}

extension ChoicePad {
  /// Types `s` one character at a time at `loc`, as the editor reports each keystroke.
  mutating func typeChars(_ s: String, at loc: Int) {
    var l = loc
    for u in s.utf16 { edit(NSRange(location: l, length: 0), String(utf16CodeUnits: [u], count: 1)); l += 1 }
  }
}
