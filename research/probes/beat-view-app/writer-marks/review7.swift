// Review-5 checks found (2026-12-04): the repros, as checks on the real BeatModel. Edits reach the model the way the
// editor sends them (`edit`, `typeText`, `replace` in review5.swift). "Another program" means the text is written to
// the file and the file opened again (`open`), with no edit reported.
import AppKit
import MarginaliaKit

@MainActor func review7() async {
  let iamb = BeatChoice.meter(Meter(.iambic, feet: 4)), ana = BeatChoice.meter(Meter(.anapestic, feet: 4))
  func stored() -> [String: String] { app.db!.beatChoices(doc: doc).mapValues { $0 } }

  print("\nReview 6, finding 1: the choice for the lines above the first heading follows edits too")
  // T1: a document with no headings; a heading typed above, then a new poem typed above that (panel closed).
  app.db!.clearBeatChoices(doc: doc)
  await open("Alpha line one is here\nAlpha line two is here\n")
  await show("Alpha line one is here"); b.choose(iamb)
  b.shown = false
  typeText("# Poem\n\n", at: 0)
  typeText("Gamma is a new line\n\n", at: 0)
  await pause(1300)
  b.shown = true
  let t1 = [await choiceAt("Gamma is a new line"), await choiceAt("Alpha line one is here")]
  check(t1 == [":none", "Poem:none"] && stored().isEmpty,
        "T1 a heading typed above the chosen lines, then a new poem above it: the new poem never shows the choice, and nothing is stored (\(t1), \(stored()))")
  // T1b: the intro deleted and a new one typed (panel open), then reopened.
  app.db!.clearBeatChoices(doc: doc)
  await open("Intro line is here\n\n# Poem\n\nAlpha line one is here\n")
  await show("Intro line is here"); b.choose(iamb)
  replace("Intro line is here\n\n", with: "")
  typeText("Brand new opening\n\n", at: 0)
  await pause(1300)
  let t1b = await choiceAt("Brand new opening")
  check(t1b == ":none" && stored().isEmpty, "T1b the intro deleted and a new one typed: the new one has no choice (\(t1b), \(stored()))")
  await open(app.text)
  let t1b2 = await choiceAt("Brand new opening")
  check(t1b2 == ":none", "T1b after reopening: still none (\(t1b2))")
  // T1c: the same change made in another program.
  app.db!.clearBeatChoices(doc: doc)
  await open("Alpha line one is here\nAlpha line two is here\n")
  await show("Alpha line one is here"); b.choose(iamb)
  await open("Gamma is a new line\n\n# Poem\n\nAlpha line one is here\nAlpha line two is here\n")
  let t1c = [await choiceAt("Gamma is a new line"), await choiceAt("Alpha line one is here")]
  check(t1c == [":none", "Poem:none"] && stored().isEmpty, "T1c the same change in another program: dropped (\(t1c), \(stored()))")
  // Kept: the top first line revised by typing in it, with the panel closed; and after reopening.
  app.db!.clearBeatChoices(doc: doc)
  await open("Alpha line one is here\nAlpha line two is here\n")
  await show("Alpha line one is here"); b.choose(iamb)
  b.shown = false
  typeText(" now", at: rangeOf(" is here").location)
  await wait("revised top line stored") { app.db!.beatChoiceRows(doc: doc)[""]?.opening == "alpha line one now is here" }
  check(app.db!.beatChoiceRows(doc: doc)[""]?.opening == "alpha line one now is here",
        "the top first line revised with the panel closed: the choice stays, stored with the new line")
  await open(app.text)
  b.shown = true
  let kept = await choiceAt("Alpha line one now is here")
  check(kept == ":iambic 4", "and opened again: still there (\(kept))")

  print("\nReview 6, finding 2: same-named poems with the same first line, swapped in another program")
  app.db!.clearBeatChoices(doc: doc)
  let d1 = "# Untitled\n\nThe river runs along the stone,\nAnd draft one ends on this line here.\n"
  let d2 = "# Untitled\n\nThe river runs along the stone,\nBut draft two ends a different way.\n"
  await open(d1 + "\n" + d2)
  await show("And draft one ends on this line here."); b.choose(ana)
  await pause(1300)
  await open(d2 + "\n" + d1)
  let t2 = [await choiceAt("But draft two ends a different way."), await choiceAt("And draft one ends on this line here.")]
  check(t2 == ["Untitled:none", "Untitled#2:none"], "T2 the drafts swapped: draft two never shows draft one's choice (\(t2))")
  await open(d1 + "\n" + d2)
  let t2b = await choiceAt("And draft one ends on this line here.")
  check(t2b == "Untitled:none", "T2 and swapped back: the choice was dropped, not kept somewhere to come back (\(t2b))")

  print("\nReview 6, finding 3: marks after a change in another program")
  let L = "And miles to go before I sleep,"
  let v1 = "The woods are lovely, dark and deep,\n\(L)\nThe end of the first version.\n\n<!--\nAn older version starts here,\n\(L)\nThe end of the old version.\n-->\n"
  await fresh(v1)
  await markLine(L, syllable: 1)
  await pause(1300)
  await open("<!--\nThe woods are lovely, dark and deep,\n\(L)\nThe end of the first version.\n-->\n\nAn older version starts here,\n\(L)\nThe end of the old version.\n")
  await show("An older version starts here,"); b.choose(.plain)
  let t6 = await marksOf(L, occurrence: 1)   // the first copy in the text is the commented one
  check(t6 == [], "T6 the marked version commented out and the old one uncommented: the old line shows no mark (\(t6))")
  await fresh("Verse a\nChorus\nEnd\n\nVerse b\nChorus\nEnd\n")
  await markLine("Chorus", syllable: 0)
  await pause(1300)
  await open("Verse b\nChorus\nEnd\n\nVerse a\nChorus\nEnd\n")
  await show("Verse b"); b.choose(.plain)
  let k1 = [await marksOf("Chorus", occurrence: 0), await marksOf("Chorus", occurrence: 1)]
  check(k1 == [[], []], "K1 the two verses' first lines swapped: neither chorus shows the mark (\(k1))")
  await fresh("Verse a\nChorus\nEnd\n\nVerse b\nChorus\nEnd\n")
  await markLine("Chorus", syllable: 0)
  await pause(1300)
  await open("Verse a\nChorus\nEnd\n\nVerse b\nChorus\nEnd\n\nA new stanza\nat the end\n")
  let k1c = [await marksOf("Chorus", occurrence: 0), await marksOf("Chorus", occurrence: 1)]
  check(k1c == [[0], []], "(control) a stanza added far below: the mark is back on its own chorus (\(k1c))")
  app.db!.clearStressMarks(doc: doc); app.db!.clearBeatChoices(doc: doc)
}
