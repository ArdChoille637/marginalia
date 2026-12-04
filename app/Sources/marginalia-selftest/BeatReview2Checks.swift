import Foundation
import MarginaliaKit

/// One check (or more) per defect the second beat view review confirmed (2026-12-04): comments that open mid-line
/// (BP-N1), markup left in lines (BP-N2), a comment above a setext underline (BP-N3), a selection's poem (MODEL-N1),
/// headings with the same name and stale choices (MODEL-N2), choices after a rename or a new file made outside the app
/// (MODEL-N3, UI-2), the footer's count (UI-N2) and the picker's label (UI-N3).
func beatReview2Checks() {
  print("Beat view: second review fixes")
  func loc(_ text: String, _ s: String) -> Int { (text as NSString).range(of: s).location }
  func at(_ text: String, _ caretIn: String, length: Int = 0, common: Bool = false) -> BeatPassage? {
    BeatPassage.at(text, selection: NSRange(location: loc(text, caretIn), length: length), commonMetre: common)
  }
  let death = "Because I could not stop for Death", kindly = "He kindly stopped for me –"
  let carriage = "The Carriage held but just Ourselves"

  // BP-N1: comments that open after verse and close on a later line.
  let a1 = "\(death) %% try \"pause\"\nhere, or keep it?\n%%\n\(kindly)\n\(carriage)\n\nWe slowly drove\n"
  let p1 = at(a1, "He kindly", common: true)
  check(p1?.lines == [death, kindly, carriage] && p1?.caretLine == 1 && at(a1, "slowly")?.lines == ["We slowly drove"],
        "BP-N1: a %% comment opened after verse hides its body, and its closing %% line doesn't open a new one (\(p1?.lines ?? []))")
  let g = "# One\n\nFirst line %% note to self\nstill the note\n%%\nSecond line\n\n# Two\n\nThird line\n"
  check(at(g, "Third")?.section.key == "Two" && at(g, "Third")?.lines == ["Third line"]
        && at(g, "Second")?.lines == ["First line", "Second line"],
        "BP-N1: a heading below a comment that closed on its own %% line keeps its own section")
  let c1 = "\(death) <!-- try \"pause\"\nhere, or keep it?\n-->\n\(kindly)\n"
  check(at(c1, "He kindly", common: true)?.lines == [death, kindly] && at(c1, "He kindly", common: true)?.caretLine == 1,
        "BP-N1: an HTML comment opened after verse: body hidden, the lone --> doesn't end the stanza")
  let d1 = "\(death) <!-- try\nhere, or keep it? -->\n\(kindly)\n"
  check(at(d1, "He kindly")?.lines == [death, kindly], "BP-N1: a comment closing on a text line hides that line")
  let e1 = "A line <!-- a --> <!-- b\nhidden body\n-->\nNext line\n"
  check(at(e1, "Next")?.lines == ["A line", "Next line"], "BP-N1: <!-- a --> <!-- b: the second, unclosed comment is tracked")
  let f1 = "Verse before\n<!-- x\ny --> verse after\n%%\nnote\n%% kept after\nmore verse\n"
  check(at(f1, "more")?.lines == ["Verse before", "verse after", "kept after", "more verse"],
        "BP-N1: verse after a closing --> or %% on the same line is kept")
  let f2 = "Head line %% a %% tail words <!-- b --> end\n"
  check(at(f2, "Head")?.lines == ["Head line tail words end"], "BP-N1: two comments on one line both go, the verse around them stays")

  // BP-N2: markup left in lines.
  let n2 = "Shall I compare thee to a summer's day? ^4c7f2a\nA [[Sonnet 18|summer’s day]] and [[Ode]]?\nThe caf&eacute; &hellip; &#8230; thee&#x2014;to &#233; &lt;b&gt;\nA [link](https://example.com/x) ![pic](a.png) ![[embed]] here[^1]\n"
  let l2 = at(n2, "Shall")?.lines
  check(l2 == ["Shall I compare thee to a summer's day?", "A summer’s day and Ode?", "The café … … thee—to é <b>", "A link here"],
        "BP-N2: block IDs, wikilinks, links, images, embeds, footnote marks and every character reference (\(l2 ?? []))")
  check(at("A &bogus; word\n", "A")?.lines == ["A &bogus; word"], "BP-N2: an unknown &name; stays as written")
  let ids = "First line\n^stanza1\nSecond line\n"
  check(at(ids, "Second")?.lines == ["First line", "Second line"], "BP-N2: a line of only ^blockid is left out, without ending the stanza")
  let br = "Shall I compare thee to a summer's day?<br>Thou art more lovely and more temperate\n"
  let pbr = at(br, "Thou")
  check(pbr?.lines == ["Shall I compare thee to a summer's day?", "Thou art more lovely and more temperate"]
        && pbr?.lineNumbers == [0, 0] && pbr?.caretLine == 0,
        "BP-N2: a <br> inside a line splits it into two lines (same document line), never joins words")
  let brStanza = "Because I could not stop for Death –<br>He kindly stopped for me –<br>The Carriage held but just Ourselves –<br>And Immortality.\n"
  check(at(brStanza, "Carriage", common: true)?.lines.count == 4, "BP-N2: a stanza written with <br>s counts its four lines")

  // BP-N3: a comment inside a stanza doesn't turn its last line into a heading.
  for c in ["%% check 'temperate' %%", "<!-- c -->"] {
    for u in ["---", "==="] {
      let t = "# Sonnet\n\nShall I compare thee to a summer's day?\n\(c)\nThou art more lovely and more temperate:\n\(u)\nRough winds do shake\n"
      check(at(t, "Shall")?.lines == ["Shall I compare thee to a summer's day?", "Thou art more lovely and more temperate:"]
            && at(t, "Rough")?.section.key == "Sonnet",
            "BP-N3: \(c) inside a stanza, then \(u): a rule, not a title; the stanza keeps both lines")
    }
  }
  let e = "Intro line\n\n%% c %%\nPart Two\n---\nbody line\n"
  check(at(e, "body")?.section.name == "Part Two", "BP-N3: a comment, then one line over ---, after a blank line, is still a title")

  // MODEL-N1: a selection's poem is the poem of its first verse line.
  let two = "# Sonnet\n\nShall I compare\nThou art more\n\n# Ballad\n\n\(death)\n\(kindly)\n"
  let from = loc(two, "\n\n# Ballad") + 1
  let sel = NSRange(location: from, length: (two as NSString).length - from)
  let ps = BeatPassage.at(two, selection: sel)
  check(ps?.section.key == "Ballad" && BeatDocument(two).section(for: sel).key == "Ballad" && ps?.lineNumbers == [7, 8],
        "MODEL-N1: a selection from the blank line above # Ballad is the Ballad's (\(ps?.section.key ?? "nil"))")
  let fm = "---\ntitle: x\n---\n# Sonnet\n\nShall I compare\n"
  check(BeatDocument(fm).section(for: NSRange(location: 0, length: (fm as NSString).length)).key == "Sonnet",
        "MODEL-N1: Select All on a file with front matter then # Sonnet is the Sonnet's")
  let across = NSRange(location: loc(two, "Thou"), length: loc(two, "He kindly") - loc(two, "Thou"))
  check(BeatDocument(two).section(for: across).key == "Sonnet", "MODEL-N1: a selection across two poems is the one it starts in")

  // MODEL-N2: headings with the same name, part headings, the empty heading.
  let dup = "# Untitled\n\nShall I\n\n# Ballad\n\nX line\n\n# Untitled\n\nSo much depends\n"
  let d = BeatDocument(dup)
  let s1 = d.section(at: loc(dup, "Shall")), s2 = d.section(at: loc(dup, "So much"))
  check(s1.key == "Untitled" && s2.key != s1.key && s2.name == "Untitled" && s2.ordinal == 2,
        "MODEL-N2: two poems both headed Untitled are kept apart (\(s1.key.debugDescription) vs \(s2.key.debugDescription))")
  check(s1.label == "Meter for “Untitled” (the first heading with this name)"
        && s2.label == "Meter for “Untitled” (the second heading with this name)", "MODEL-N2: the label says which one: \(s2.label)")
  let parts = "# The Tower\n\n## I\n\nA line\n\n# The Field\n\n## I\n\nB line\n"
  let dp = BeatDocument(parts)
  check(dp.section(at: loc(parts, "A line")).key != dp.section(at: loc(parts, "B line")).key,
        "MODEL-N2: part headings (## I) in two poems are kept apart")
  let empty = "Opening words\n\n#\n\nUnder the empty heading\n"
  let de = BeatDocument(empty)
  check(de.section(at: loc(empty, "Opening")).key == "" && de.section(at: loc(empty, "Under")).key != "",
        "MODEL-N2: an empty # heading doesn't share \"\" with the lines above it")
  check(d.sectionKeys == ["Untitled", s2.key, "Ballad"] && BeatDocument("Just verse\n").sectionKeys == [""],
        "MODEL-N2: the document's section keys (stale choices are anything else)")

  // UI-N3: the label for "" and heading markup.
  check(de.section(at: loc(empty, "Opening")).label == "Meter for the lines above the first heading"
        && BeatDocument("Just verse\n").section(at: 0).label == "Meter for this document",
        "UI-N3: \"\" is labelled as the lines above the first heading when the document has headings")
  let names = ["# *Sonnet* 18", "# <i>Sonnet</i> 18", "# Sonnet 18", "# **Sonnet 18**", "# `Sonnet` 18", "# _Sonnet_ 18",
               "# [Sonnet 18](https://example.com)", "# [[Sonnet 18]]", "# Sonnet&nbsp;18 ^id1"]
    .map { BeatDocument("\($0)\nverse\n").section(at: 0).name }
  check(Set(names) == ["Sonnet 18"] && BeatDocument("# [[Sonnet 18|S18]]\nx\n").section(at: 0).name == "S18"
        && BeatDocument("# snake_case_name\nx\n").section(at: 0).name == "snake_case_name",
        "UI-N3: heading markup is taken off the name and the key (\(Set(names)))")

  // UI-N2: the footer's count.
  func lines(_ n: Int, _ p: String = "Verse") -> String { (1...n).map { "\(p) \($0)" }.joined(separator: "\n") }
  let w41 = at(lines(41), "Verse 41", common: true)
  check(w41?.countText == "showing 39 of 41 lines", "UI-N2: a 39-line window on a 41-line stanza says so (\(w41?.countText ?? "nil"))")
  let w60 = at(lines(60), "Verse 30\n")
  check(w60?.countText == "showing 40 of 60 lines", "UI-N2: a 60-line stanza gives its real length (\(w60?.countText ?? "nil"))")
  let pair = lines(30, "First") + "\n\n" + lines(30, "Second")
  let wsel = BeatPassage.at(pair, selection: NSRange(location: 0, length: (pair as NSString).length))
  check(wsel?.countText == "showing 39 of 60 lines", "UI-N2: two 30-line stanzas selected (\(wsel?.countText ?? "nil"))")
  check(at("One line\n", "One")?.countText == "1 line" && at("A\nB\n", "A")?.countText == "2 lines", "UI-N2: no cut, no \"showing\"")

  beatFileChecks()
}

/// MODEL-N3 / UI-2 / model/beat-choice-keyed-by-absolute-path: a file renamed, deleted or recreated outside Marginalia.
func beatFileChecks() {
  print("Beat view: choices and files changed outside Marginalia")
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("marginalia-beatfiles-\(UUID().uuidString)")
  try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  guard let db = try? AppDatabase(url: dir.appendingPathComponent("app.sqlite")) else { check(false, "temp database opens"); return }
  let vault = dir.appendingPathComponent("vault", isDirectory: true)
  try? FileManager.default.createDirectory(at: vault, withIntermediateDirectories: true)
  let ws = Workspace(root: vault)
  let fm = FileManager.default
  func put(_ name: String, _ text: String) { try? Data(text.utf8).write(to: vault.appendingPathComponent(name)); Thread.sleep(forTimeInterval: 0.02) }
  func created(_ rel: String) -> Double? { ws.created(relativePath: rel)?.timeIntervalSince1970 }
  func text(_ rel: String) -> String { (try? String(contentsOf: vault.appendingPathComponent(rel), encoding: .utf8)) ?? "" }
  func folder() -> [String] { ((try? ws.list()) ?? []).map(\.relativePath) }
  func choose(_ rel: String, _ c: String) {
    db.setBeatChoice(c, doc: rel, section: "")
    db.recordBeatFile(doc: rel, created: created(rel)!, opening: BeatDocument(text(rel)).opening)
  }
  func open(_ rel: String) -> AppDatabase.BeatFileCheck {
    db.reconcileBeatChoices(doc: rel, created: created(rel)!, opening: BeatDocument(text(rel)).opening,
                            createdOf: created, folder: folder)
  }

  // The app's own save keeps the creation date (an atomic write would make a new one).
  put("Saved.md", "Shall I compare thee\n")
  let before = created("Saved.md")
  Thread.sleep(forTimeInterval: 0.05)
  _ = try? ws.write("Shall I compare thee\nThou art more lovely\n", to: DocFile(url: vault.appendingPathComponent("Saved.md"), relativePath: "Saved.md"))
  check(before != nil && created("Saved.md") == before, "Marginalia's own save keeps the file's creation date")
  choose("Saved.md", "iambic 5")
  _ = try? ws.write("A new first line\n", to: DocFile(url: vault.appendingPathComponent("Saved.md"), relativePath: "Saved.md"))
  check(open("Saved.md") == .same && db.beatChoices(doc: "Saved.md") == ["": "iambic 5"],
        "a file saved in Marginalia, first line changed, keeps its meter")

  // Renamed outside, then a new file at the old name; the new file opened first.
  put("Untitled.md", "Shall I compare thee to a summer's day?\n")
  choose("Untitled.md", "iambic 5")
  try? fm.moveItem(at: vault.appendingPathComponent("Untitled.md"), to: vault.appendingPathComponent("Ode.md"))
  put("Untitled.md", "So much depends\nupon a red wheel barrow\n")
  check(open("Untitled.md") == .movedTo("Ode.md") && db.beatChoices(doc: "Untitled.md").isEmpty,
        "a new file made outside at a renamed file's old path starts with no meter")
  check(open("Ode.md") == .same && db.beatChoices(doc: "Ode.md") == ["": "iambic 5"], "the renamed file keeps its meter")

  // Renamed outside, then a new file at the old name; the renamed file opened first.
  put("Draft A.md", "When I consider how my light is spent\n")
  choose("Draft A.md", "iambic 5")
  try? fm.moveItem(at: vault.appendingPathComponent("Draft A.md"), to: vault.appendingPathComponent("Sonnet.md"))
  put("Draft A.md", "A different poem entirely\n")
  check(open("Sonnet.md") == .adopted(from: "Draft A.md") && db.beatChoices(doc: "Sonnet.md") == ["": "iambic 5"],
        "a file renamed outside Marginalia finds its meter at its old path")
  check(open("Draft A.md") == .none && db.beatChoices(doc: "Draft A.md").isEmpty, "and the new file at the old path has none")

  // Deleted and made again outside with other words: no meter.
  put("Draft.md", "Old words of a poem\n")
  choose("Draft.md", "anapestic 3")
  try? fm.removeItem(at: vault.appendingPathComponent("Draft.md"))
  put("Draft.md", "A different poem entirely\n")
  check(open("Draft.md") == .dropped && db.beatChoices(doc: "Draft.md").isEmpty,
        "a file deleted and made again outside, with other words, starts with no meter")

  // Saved by another program as a new file (Syncthing, some editors), same first line: still this poem's.
  put("Synced.md", "Because I could not stop for Death\nHe kindly stopped for me\n")
  choose("Synced.md", "common")
  let tmp = vault.appendingPathComponent(".Synced.tmp")
  try? Data("Because I could not stop for Death –\nHe kindly stopped for me\nThe Carriage held\n".utf8).write(to: tmp)
  _ = rename(tmp.path, vault.appendingPathComponent("Synced.md").path)   // a new file over the old one, as Syncthing does
  check(created("Synced.md") != db.beatFile(doc: "Synced.md")?.created && open("Synced.md") == .sameText
        && db.beatChoices(doc: "Synced.md") == ["": "common"],
        "a file another program saved as a new file, same first line, keeps its meter")

  // A copy (same creation date, both still there) doesn't take the original's meter.
  db.setBeatChoice("plain", doc: "Orig.md", section: "")
  db.recordBeatFile(doc: "Orig.md", created: 1000, opening: "x")
  let copy = db.reconcileBeatChoices(doc: "Copy.md", created: 1000, opening: "x", createdOf: { $0 == "Orig.md" ? 1000 : nil },
                                     folder: { ["Orig.md", "Copy.md"] })
  check(copy == .none && db.beatChoices(doc: "Orig.md") == ["": "plain"], "a copy of a file doesn't take its meter")

  // Choices stored before files were told apart are kept, and the file is noted from then on.
  db.setBeatChoice("trochaic 4", doc: "Old.md", section: "")
  check(db.reconcileBeatChoices(doc: "Old.md", created: 5, opening: "", createdOf: { _ in nil }, folder: { [] }) == .same
        && db.beatFile(doc: "Old.md")?.created == 5, "choices stored before this check are kept, and the file noted")

  // A renamed heading's choice is forgotten (MODEL-N2), so a later heading with that name starts with none.
  db.setBeatChoice("common", doc: "Poems.md", section: "Ballad")
  db.setBeatChoice("iambic 5", doc: "Poems.md", section: "Sonnet")
  db.pruneBeatChoices(doc: "Poems.md", keep: BeatDocument("# Sonnet\n\nShall I\n\n# Song\n\nIt was\n").sectionKeys)
  check(db.beatChoices(doc: "Poems.md") == ["Sonnet": "iambic 5"], "a choice for a heading the document no longer has is forgotten")
}
