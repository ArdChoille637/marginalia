# Build plan — v0.1 (2026-11-29)

**Your go-ahead (2026-11-29):** "Start building the app". This ends the design-only phase. Nothing below is built yet; this plan is for your approval first.

## What gets built first, and why

**Build 1 = Marginalia for essays.** It's a real writing app you can use every day, and its Review mode runs the essay pipeline that has already passed testing (Call 6 → tiers → exact words → second check → people cues: 7/10 caught, 11/11 clean).

Line editing for fiction (Calls 1–2, validator V1–V9, habit profile) comes **after your gold set**. Its thresholds can only be set on your own prose, and shipping it before then would mean guessing. Story notes, storyboard and the overnight agent come after that.

## How it's laid out (all Swift, Command Line Tools only, no Python)

| Part | What it is |
|---|---|
| `app/Sources/MarginaliaKit` | The engine room, shared by everything: your Markdown files, the database (`.marginalia/app.sqlite`, through macOS's built-in SQLite, no download), the model engine (Gemma 4 E4B from ExtSSD via MLX), the essay pipeline (moved over from the demo with no changes), the fallacy definitions table, the metrics log |
| `app/Sources/Marginalia` | The app window: binder, editor, margin, settings |
| `app/Sources/marginalia-check` | A command-line version of the same pipeline. I use it for headless tests; later it runs your gold set |
| `app/bundle.sh` | Builds `Marginalia.app` |

The code goes in this repo under `app/`. Build files go on ExtSSD, next to the existing build kit, so the Mac's disk stays light.

## Slices

Each slice ends the same way: I run the app, drive it through a test like the demo test, fix what breaks, and commit and push. You get something to try at every step.

| # | Slice | What you can do at the end |
|---|---|---|
| **1** | **Writing shell** ✅ | Open a folder of Markdown files (works with Obsidian). Binder of files on the left, a calm editor in the middle, autosave. Themes: Linen, Slate, Sepia, High contrast, plus font, size, line height and column width. Focus mode. Apple's Writing Tools switched off inside the editor. **No AI yet** |
| **2** | **Essay Review** ✅ | Drafting / Review toggle and ⌘; just like the demo, on your real files. Margin dots and cards. Loudness: quiet / normal / everything. "What the checks dropped" is saved to `app.sqlite`. Every count goes into the metrics table, never on screen |
| **3** | **Claim inventory** ✅ | A panel listing your claims as your exact sentences, with type, stance and support. Coverage notes ("no counterargument found"). Click a claim to jump to it |
| **4** | **"You also wrote about this"** ✅ (replaces the contradiction finder, which failed its probe, research/18) | Select a claim and see up to 3 of your own sentences on the same topic, from any file in the folder. No verdict: whether they conflict is yours to judge. Qwen3-Embedding, strict cutoff (research/19) |

**Later** (each needs more input from you first):
- line editing and the habit profile (gold set);
- overnight notes and the morning change list;
- fiction story notes and storyboard;
- the argument map;
- "See it done well" passages from the public-domain library.

## Slice 1: done 2026-11-29
Code: [app/](../app) (`MarginaliaKit` + `Marginalia` + `marginalia-selftest`). App: `/Volumes/ExtSSD/Claude/marginalia-build/Marginalia.app`.

**Self-test:** 30/30 pass. It covers:
- files: UTF-8 round trip, refuses non-UTF-8 files, unique names, safe rename, hidden folders skipped;
- focus paragraphs;
- theme contrast: text at least 10.6:1, highlight at least 6.3:1.

**Driven test** (real window, background control):

| Feature | Result |
|---|---|
| Opens the folder; binder grouped by sub-folder; `.obsidian` hidden | pass |
| Switch files; last file restored on relaunch | pass, after a fix (the row tag sat inside the context menu, so nothing could be selected) |
| Typing autosaves to the .md file within 1 s; Undo also saves | pass |
| New Document lands in the current sub-folder | pass |
| A file changed or added in Finder/Obsidian while the app is open shows up live | pass, after a fix (it now watches the folder with FSEvents) |
| Focus mode dims all but the current paragraph and follows the caret | pass, after a fix (it was lost when switching files) |
| Typewriter scrolling keeps the line mid-window | pass, after 2 fixes (no room above line 1; zero size at launch) |
| Themes (Linen → Slate), Bigger Text | pass |
| Writing Tools: inert in the editor, and its menu is removed | pass, after a fix (the menu kept coming back) |
| Rename dialog opens with the name filled in | pass. Typing the new name needs full-screen control, so the rename itself is only covered by the self-test |

**Choices made along the way:**
- Spelling underlines are a setting, **off by default**, because macOS draws them in red (SPEC: no red).
- One window, no tabs.
- The binder highlight follows your macOS accent colour (yours is orange). Say if you'd rather have the app's calmer colour.
- Rename and Show in Finder are in the File menu (⇧⌘R, ⌥⌘R) as well as the right-click menu.

## Slice 2: done 2026-11-29
Code: new `MarginaliaEngine` (Gemma 4 E4B on MLX, offline, from ExtSSD), plus `Essay`, `EssayPipeline`, `EssayPrompts` and `AppDatabase` in `MarginaliaKit`, and `ReviewModel` and `MarginView` in the app. Also `marginalia-check <file.md>`, a headless runner that prints the same flags without opening the window.

**What Review does:**
- It uses the same pipeline the probes tested, `c6 screen judge2 virtue cues3`. The prompts are copied word for word from the demo.
- Each paragraph's result is cached by a hash of the pipeline version, your thesis and the paragraph. Re-reviewing only reads what changed.
- Flags are pinned to your quoted words. Change the words and the flag goes away.
- The thesis comes from `thesis:` in front matter, or you type it in the margin.
- Dismissals apply to one document. "Never flag this kind" applies everywhere, and Settings → Review undoes it.
- Everything is saved in `.marginalia/app.sqlite` inside your writing folder: thesis, cache, rejections, dismissals, mutes and metrics. Settings → Data exports the metrics as CSV or deletes them.

**Self-test:** 66/66 pass. It adds Markdown paragraph splitting, quote anchoring, the phrase-rule screen, the pipeline rules (run against a stand-in model) and the database.

**Headless check** (`marginalia-check` on the Paine sample): the same 5 flags as the demo. One analysis flag was dropped by the second check, with its reason logged.

**Driven test** (real window, opened from Finder, background control):

| Feature | Result |
|---|---|
| Review Now: model loads (~10 s), 4 paragraphs read, 5 cards | pass, 42–46 s in total |
| Re-review with nothing changed | pass: 0 s, "4 unchanged, not re-read" |
| Click a card: editor scrolls to its words and marks them | pass, after a fix (an overlapping flag painted over the selected one; it now gets a stronger wash and an underline) |
| Caret inside flagged words selects the card | pass |
| What the checks dropped | pass (Loaded question, "second check said no", with its reason) |
| Loudness Quiet / Everything | pass (top 3 by tier, "2 more at loudness Everything") |
| Dismiss a card | pass; the next flag moves up |
| Never flag … then Settings → Flag again | pass |
| Edit the flagged words | pass: both ¶1 flags vanished at once; re-review read 1 paragraph, cached 3, 17 s |
| New document with no thesis | pass: margin asks for one; Review Now (or Return) saves it and runs |
| Settings → Data | pass (database path, export, delete). The CSV export itself is covered by the self-test |

**Fixed along the way:**
- **The app was never really signed.** bundle.sh hid the error. Two files were in places macOS won't sign: resource bundles in the app's root folder and `mlx.metallib` beside the binary. Both now live under `Contents/Resources`, and bundle.sh fails loudly if signing fails.
- **Model load hung when opened from Finder.** Fixed by the signing certificate (below). The model now loads normally, not only from the shell.
- **Theme picker in Settings was blank.** A pop-up menu can't draw the swatch rows. It now uses text, with a swatch beside it.

**Known limit:** typing into the app in the background doesn't send Return or arrow keys, so those were checked with Review Now and by editing the file on disk. You'll use the real keyboard, so this only affects my tests.

## Slice 3: done 2026-11-29
Code: `MarginaliaKit/Claims.swift` (support cues, counterarguments, coverage notes). The Claims tab is in `MarginView`, and `ReviewModel` places the claims. `marginalia-check` now prints claims, support and coverage.

**What you get:** in Review, the margin has **Flags / Claims** tabs. Review ▸ Show Flags / Show Claims also switches them (⌥⌘1 / ⌥⌘2).

The Claims tab shows:
- **Coverage notes** at the top:
  - "No counterargument found."
  - "Counterargument with no response found.", quoting the counterargument;
  - "No support found for N of M claims."
- **A type count**, such as "5 factual · 1 causal · 1 normative".
- **Each claim as your exact sentence**, in document order, with:
  - its paragraph, type and stance ("for the thesis");
  - "factual claim — unverified" where Call 6 says so;
  - its support, or "Support: none found".

Clicking a claim or note jumps to the words. Putting the caret inside a claim selects it. In the Claims tab, your claim sentences are the washed text. Claim strength stays hidden; it's logged only.

**How it decides** (my call, so it can be changed):
- **Type and stance** come from Call 6, as before.
- **Support and coverage use phrase rules, not a new model call.** A new call would need its own probe test first. Each rule quotes your own sentence, so it's extractive and cited by construction. The panel says "found by phrase rules".
- **Support** is any evidence cue in the claim's paragraph:
  - statistic: percent, large numbers, "1 in 5";
  - study: survey, study, poll;
  - expert: "according to", "economists said";
  - quotation;
  - example: "for example", "such as";
  - anecdote: "I remember", "my father";
  - analogy: "just as";
  - definition: "is defined as".

  A bare year is not a statistic. A claim's own quotation marks don't count as its support.
- **A counterargument** is a Call 6 claim marked "against", or a sentence like "critics argue" or "some people say". It counts as **answered** if a reply word (but, however, yet, in fact…) follows it in the same paragraph or opens the next one.
- **A claim that isn't your exact words is left out** of the inventory and listed in "What the checks dropped" (SPEC: never a paraphrase).

**Self-test:** 83/83 pass (17 new: support kinds, verbatim quotes, years, counters answered or not, coverage counts, paraphrases excluded).

**Headless and driven test** on a test essay about free buses (written for the test, in the scratchpad, not the repo):

| Check | Result |
|---|---|
| 7 claims, types and stances, in document order | pass |
| ¶1 claims cite the survey, the 41 percent figure and the Kansas City example; the other 5 show "none found" | pass |
| "Critics argue … But …" counts as answered; "Some people say …" with no reply gets a coverage note quoting it | pass |
| Click the note: editor jumps to ¶4 and marks it | pass (the margin then selects the ¶4 claim, which is the same sentence) |
| Caret in ¶2 selects the ¶2 claim | pass |
| Show Flags: washes switch to flag words (none here) | pass |
| Add a reply to ¶4 on disk, then Review: the note goes, 1 paragraph re-read, 4 cached | pass, 13 s including model load |
| Metrics `claim_support` and `coverage_note` logged | pass |

**Fixed during the test:** a claim that contains a statistic listed its own sentence twice, as statistic and as study. Support is now one line per sentence, and "in the claim itself" replaces repeating your claim.

**Known limits of phrase rules:** support is per paragraph, so two claims in one paragraph share it. A reply word like "but" or "still" may count as an answer when it isn't one. Both are visible and easy to check against your text. A model check could come later, after a probe test.

## Slice 4: done 2026-11-29 ("You also wrote about this")
Code:
- `MarginaliaKit/SameTopic.swift`: candidate sentences, cosine, cutoff, the cache-aware index;
- `MarginaliaEngine/QwenEmbedder.swift`: Qwen3-Embedding 0.6B on MLX, offline;
- the vector cache table in `AppDatabase`;
- the "You also wrote about this" section in `MarginView`, with find, open and Back in `ReviewModel`;
- `marginalia-check --same-topic <folder> "<sentence>"` and `--pair`.

**What you get:** in the Claims tab, select a claim. Under it, "You also wrote about this" lists **up to 3 of your own sentences on the same topic**, from any Markdown file in the folder, with file and ¶. Click one:
- in this document: the editor scrolls to it and marks it;
- in another file: that file opens at the sentence, and **Back to …** at the top of the margin returns you to the claim.

If nothing is close enough, it says so. It never says whether two sentences agree or conflict ("Matched by topic only. Whether they agree is yours to judge.").

**How it decides** (research/19 round 3, your choice "Build, stricter cutoff"):
- `mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ` (333 MB on ExtSSD) with the probe's exact settings: last-token pooling with the padding mask, the same instruction on both sides, no noun gate.
- **Cutoff 0.67.** On Paine: 77% same topic, 0% unrelated. It shows something for about 30% of claims.
- **Candidates:** 8–60-word sentences. No headings, no questions, no lines with links. Your own claim's paragraph is skipped.
- **Offline:** the model never downloads. If ExtSSD or the model folder is missing, the margin says so.
- **First use of a folder** embeds every sentence once and stores the vectors in `.marginalia/app.sqlite`. After that, only new or edited sentences are embedded, so each selection searches the whole folder in well under a second. Files are re-read on every selection, so edits anywhere show up.

**Tests:**
- **Self-test:** 94/94 pass (11 new, with a fake embedder):
  - candidate filter and paragraph numbers;
  - each sentence embedded once;
  - vectors read back from the database byte-exact;
  - own paragraph skipped;
  - cutoff respected;
  - best first.
- **The app's embedder matches the probe:** pair t033 scores 0.670 against the probe's 0.668.

**Driven test in the app** (Buses and Bridge test essays, in the scratchpad):

| Check | Result |
|---|---|
| Select "Fares also slow buses down…": model loads from ExtSSD, then "Nothing else in this folder is close enough in topic" | pass |
| Select "Critics argue … cost too much": shows ¶4 "Some people say … nowhere else to go" (0.73) | pass |
| Click it: editor scrolls and marks the sentence, claim stays selected | pass |
| Add a same-topic sentence to Bridge on disk, reselect the claim: the Bridge sentence shows (0.89) without a restart | pass |
| A loosely related Bridge sentence (0.59) stays hidden | pass |
| Click the Bridge match: Bridge opens at the sentence, "Back to Buses" shown | pass |
| Back: Buses reopens with the claim selected and its match shown | pass (after a fix) |
| Metrics `same_topic` and `same_topic_opened` logged | pass |

**Fixed during the test:**
- **Back lost the claim:** the reloaded editor reported its caret at the top, and that cleared the selection. Caret reports are now ignored for 1 s after Back.
- **Results were kept per claim:** later edits to files wouldn't show. Each selection now searches again; it's cheap because vectors are cached.

**Speed:**
- **First indexing of a large folder:** 5,329 Paine sentences took 128 s. Sorting sentences by length before batching cut it from 220 s.
- **Shown while it runs:** "Reading your folder for the first time: n of N sentences".
- **Interrupting is safe:** stopping partway keeps what's done.

**Known limits:**
- **About 1 in 4 matches may be only loosely related** on the Paine numbers. That rests on 15 labelled pairs, about ±12 points.
- **Untested on your own prose:** the gold set isn't in yet.
- **Paragraph numbers need blank lines:** a plain text file with no blank lines counts as one paragraph.

## Phase D: the beat view (built 2026-12-03, branch `beat-view`)
Your decision (2026-12-03): **"You pick the meter."** How a choice is kept is in DECISIONS (2026-12-03, "kept per poem"). **Changed 2026-12-04 ("Only when confident"):** with no choice, the app now suggests a meter when detection is sure. See "Detection wired" below.

Code:
- `MarginaliaKit/BeatPassage.swift`: which lines the panel shows (the stanza at the cursor, or the selected lines, up to 40), which poem (section) the cursor is in, and how Markdown is read (headings, front matter, code blocks, comments, block quotes, HTML tags and entities);
- `MarginaliaKit/AppDatabase.swift`: the `beat_choice` table (file + heading → choice), which follows renamed files, and `beat_file` (which file the choices were made for: its creation date and first line), so a file renamed, deleted or made again in Finder or Obsidian keeps or loses its choices as it should;
- `Marginalia/BeatModel.swift`: works out the passage and scans it off the main thread, 150 ms after you stop typing or moving. While the panel is closed it scans nothing; it only keeps your marks and meter choices with their lines and poems as you edit;
- `Marginalia/BeatView.swift`: the panel;
- `bundle.sh` copies the pronouncing dictionary (CMUdict, BSD-style licence) into the app; Settings → Data credits it and shows the licence.

**What you get:** View → Beats (⌥⌘B) or the metronome button opens a panel to the right of the editor.
- **Header:** "Meter for “<poem>”" and a menu: Choose the meter… / iambic, trochaic, anapestic, dactylic (with beats a line, 1–8) / common metre / plain stress.
- **Until you choose:** (as built on 2026-12-03) the panel asked you to. Since detection was wired, it shows Marginalia's suggestion instead; see "Detection wired" below.
- **Once you choose:** each line of the stanza at the cursor, with a mark over every syllable: `/` stressed, `x` light, `?` not in the dictionary. Marks on a beat are bold in the accent colour; marks off the beat are muted. So a muted `/` is a stress off the beat, and a coloured `x` is a light syllable on one. Under the line, what the scan noticed, in plain words (including built words: "built: wedding-guest = wedding + guest"). Common metre shows "4 beats" / "3 beats" beside each line.
- **The line with the cursor** has a bar beside it, and the list scrolls to follow the cursor.
- **Plain stress** (for free verse) shows stressed and light syllables with no beat grid.
- **VoiceOver** reads each line, then where the beats fall, stresses off the beat, light syllables on a beat, and words not in the dictionary.

**Tests:**
- **Self-test:** 651/651 pass (stanza and selection windows, Markdown, code fences, front matter, CRLF and U+2028 line ends, non-ASCII offsets, the 40-line cut, the choice table, the 7 passage defects from the first review, the second review's fixes, and research/25a's wording checks).
- **First review** (workflow, 2 finders + skeptics): 19 confirmed findings, all fixed in `e0c5f39`.
- **Second review** (2026-12-04): 13 open findings, all fixed in "Beat view: review-2 fixes". In plain words:
  - The panel now scrolls to the cursor's line in every poem, not only one at the very top of the file.
  - A file renamed in Finder or Obsidian keeps its meter. A new file made at the old name, or a file deleted and made again with other words, starts with none. (Marginalia's own save now keeps a file's creation date, which is how it tells the files apart; a file another program saves as a new file keeps its meter if its first line is the same.)
  - Two poems with the same heading (two "Untitled", or "I" in two poems) each get their own meter, and the label says which one. (Third review: adding or removing a poem of the same name above them no longer moves their meters; see below.) An empty `#` heading is its own poem. A choice for a heading that's been renamed or removed is forgotten the next time the file opens or you choose a meter, so a later poem with the old name starts with none.
  - A selection belongs to the poem of its first verse line (a drag that starts on the blank line above a heading belongs to the poem below).
  - Comments that open partway through a line and run over several lines are hidden properly; verse after a comment closes is kept.
  - `<br>` inside a line splits it into two lines. Every HTML character reference is read (`&eacute;` as é, `&hellip;` and `&#8230;` as …). Links and wikilinks keep their text; images, embeds, footnote marks and Obsidian block IDs (`^abc123`) go.
  - A comment inside a stanza no longer turns its last line into a heading when `---` follows.
  - The footer gives real counts ("showing 39 of 41 lines"). The label says "the lines above the first heading" when that is what the choice covers, and heading markup (`*Sonnet* 18`, `[[Sonnet 18]]`) is taken off the name.
  - The window's least width follows the binder's real width (wider, narrower or hidden), so the beat panel never runs off the window's edge.
  - App-level checks (scrolling, files changed outside the app, window width) are in `research/probes/beat-view-app/` (`run.sh`; results before and after in `results.txt`).
- **Plain wording under a line** (research/25a, 2026-12-04): the three gaps research/25's verifier found are fixed. A stressed syllable off the beat now gets a note when the beat beside it is stressed too ("Hangs is stressed but isn't on a beat; beat 1, Thrush, is stressed too."). A built word said in fewer syllables says so ("loveliest is said shorter, in 2 syllables."). "Shorter" is kept only for a word really said shorter than usual ("cheer'd is said in 1 syllable.", not "shorter"). No mark or beat changed on any scored line.
- **Driven test in the app:** _pending (after research/25 freezes the scanner and the branch is merged)_.

**Your own stress marks** (built 2026-12-04, your decision "This line only"):
- **Click a syllable** (its letters or its mark) to set your own mark: stressed, then light, then back to the dictionary's reading. Control-click gives a menu: Mark stressed / Mark light / Use the dictionary's reading. With keyboard focus on a syllable (Tab, when the Mac's "Keyboard navigation" setting is on), Space steps the mark and S, L or D set it.
- **A piece that holds more than one syllable** (rare: a letter said as several, like *w*, "double-u"): a click, Space and S, L, D change one of its syllables at a time. Its mark is shaded. With keyboard focus, the left and right arrow keys choose another. VoiceOver says which one it is and has actions for each syllable ("Mark syllable 2 stressed").
- **Your marks are underlined**, and the footer says so ("underlined: a mark you set"). Under the line a note says it's yours: "You marked com (in compare) as stressed; the dictionary reads it light." VoiceOver says "your mark" on that syllable.
- **The beats re-fit around your marks.** Each word keeps the reading it had, so nothing else moves; only where the beats fall can change. A syllable you mark is never promoted or demoted. Works in plain stress too (no beats then). On a word the dictionary doesn't have, your mark replaces the `?`.
- **Kept per line, never in the file:** the folder's database holds each mark by file, by line, and by which syllable of which word it is on (the `stress_mark` table). So a mark stays on its syllable under any meter, even when another meter reads an earlier word in more or fewer syllables (*th'eternal* or *th' eternal*, *ev'ry* or *every*). Change the line's text and its marks are gone, for good. Marks follow a renamed file, as meter choices do; a new file at an old name starts with none.
- **The rule for where a mark goes:** when the app isn't sure which line a mark belongs to, it drops the mark. While the file is open, a mark never shows on a line you didn't mark. When the file opens, a mark can land on a line you didn't mark in one case only, a case the file can't tell apart from yours: see "Where a mark can land" below. (Review-4 follow-up and reviews 5 and 6, 2026-12-04.)
- **While the file is open, marks follow your edits.** The app watches each edit the editor makes, the way it moves the text. A line you change loses its marks at once. A line you delete takes its marks with it. A line you add, or paste, has none. Every other line keeps its own marks, however many copies of its words there are (a refrain, a chorus, two lines side by side). Nothing is guessed while the file is open.
- **When the file opens** (or is changed by another program and read again), the marks are put back one line's words at a time (reviews 5 and 6). A mark goes back only to a line with:
  - the same words;
  - the same verse line just above it and just below it ("no line above" or "no line below" counts too);
  - the same place among the lines with those words (first, second, and so on, from the top).
  - If the file's verse lines aren't exactly as they were when the marks were stored, two more things must hold: the number of lines with those words is the same, and no other line with those words has the same neighbours. If anything here fails, every mark on those words is dropped.
  - Review 6 made this stricter. Before, words on one line kept their marks wherever that line was, and a refrain copy didn't need its old place among the copies.
- **What can still be lost:**
  - Marks on a line an edit touches, even if you type it back as it was.
  - Marks on lines that one edit replaces: a paste over several lines, a cut, or Replace All.
  - Undo doesn't bring marks back. Delete a marked line and undo, and the line comes back without its marks.
  - Marks on a line that a comment hides when you close the file.
  - After the file is changed in another program (or if the app crashes within a second of an edit, before it stores where the marks are): every mark on a line whose line above or below changed, or that moved among the lines with its words; and every mark on words whose number of lines changed, or that are on two lines with the same neighbours.
- **Where a mark can land on a line you didn't mark:** only when the file opens, and only on a line with the same words, the same line above and below, and the same place among the lines with those words, as your marked line had. That happens if your marked line was deleted (in another program, or just before a crash) and the same words were written again in its place. The file alone can't tell that line from yours.
- **A line broken with `<br>` and a comment** (review 5): each part of the line is kept with the comment state it starts in. So a comment opened above the line, which changes which parts show, hides the marks instead of moving them to another part. They show again when the comment is closed.
- **A mark on a syllable this meter leaves out** (you marked the middle of *every*, and this meter reads *ev'ry*) isn't shown, but it's kept and comes back with a meter that reads the syllable. The footer says so when it happens.
- **"Clear my marks in this stanza"** (or "in these lines" for a selection) in the footer forgets the marks on the lines shown, including any this meter leaves out. The same line elsewhere (another stanza, another poem) keeps its own.
- **Just after you type,** the panel shows the old scan for a moment. A click in that moment isn't taken (it could land on a line that has changed): the panel catches up at once, and you click again.
- **Nothing changed for lines without marks:** research/25's regression sets gave the same scan, word for word, before and after (0 right→wrong, every column but the timing identical, and the two 40-line passages identical in 7 meters).
- **Tests:** self-test 872/872 (the checks cover the scanner with and without marks, the table, each third- and fourth-review fix, the review-4 follow-up's rules and repros, and reviews 5 and 6). A harness drives the real panel model on a temporary folder and draws the lines (click, menu, re-fit, plain stress, clear, reopen, changed line, and each third- and fourth-review fix and follow-up and review-5 and review-6 repro, with edits sent the way the editor sends them): `research/probes/beat-view-app/writer-marks/` (`run.sh`; `harness-results.txt` and `renders/` beside it; the regression runs are in `regression/`, the third review's in `results-review3.txt`, the fourth's in `results-review4.txt`, the follow-up's in `results-review5.txt`, review 5's in `results-review6.txt`, review 6's in `results-review7.txt`; the timing probe is in `timing/`).
- **Third review** (2026-12-04, of your own marks and the per-poem meter; the first two reviews are above. Workflow: finders, then a skeptic who tried to disprove each finding): 8 confirmed findings (two pairs were the same defect found twice), all fixed. In plain words:
  - A click could erase a mark you'd set on another word. Marks were kept by their place in the line, and another meter can move places. Now each mark is kept by its word and the syllable in it, and a click replaces only the mark on the syllable you clicked.
  - A mark could slide to the next syllable when a meter read *th' eternal* as *th'eternal*. Now *e-* always counts as the first syllable of *eternal*, joined or not, and the note names the syllable you marked.
  - Copies of one line (a refrain) shared marks, and "Clear my marks" cleared every copy. Now each copy is its own line.
  - Two poems with the same heading traded meters when one was added or removed above them. Now each choice is kept with its poem's first line and follows it. A poem whose first line you edit keeps its meter by its place.
  - A mark on a syllable the meter leaves out was hidden, and the clear button didn't show. Now the button shows and clears it, and the footer says it's there.
  - A click made just after typing could be lost without a sign. Now it isn't taken, and the panel catches up at once.
  - A piece holding several syllables could only change its first by keyboard or VoiceOver. Now arrows choose the syllable, and VoiceOver has actions for each.
  - Results: self-test 710/710; harness all pass (`writer-marks/harness-results.txt`, renders 6 to 8); research/25 regression 0 right→wrong, every column but the timing identical, both 40-line passages identical in 7 meters (`writer-marks/regression/results-review3.txt`); the app-level probe as before (`results-review3.txt`: the same single out-of-date scroll check fails, nothing new).
- **Fourth review** (2026-12-04, of the third review's fixes; workflow: finders, then a skeptic who tried to disprove each finding): 5 confirmed findings, all fixed. In plain words:
  - Marks on a refrain could jump to another copy. Copies were told apart by counting from the top. So adding, deleting or changing a copy above moved marks onto the wrong copy, and the untouched copy lost its own for good. Now each copy is found by the lines around it. A changed line loses its marks, and they go nowhere else. (Skeptics broke this; see the follow-up below.)
  - A meter choice could move to a new poem. That happened when you revised a poem's first line and then added a poem with the same heading above it. Now, as you type, the panel keeps the first line stored with each choice up to date. It stores it a second after you stop, not on every keystroke. When it can't be sure which poem is which (two changes at once, or two poems of the name with the same first line), it waits and stores nothing. Known limit: this only happens while the panel is open. If both edits are made with the panel closed, or in another program, the choice can still move. (The follow-up below drops an unsure choice instead.)
  - Marks from an earlier test build were moved into the new table with the wrong syllable numbers, and not in one step. That table was never in a build you ran, so the move is gone. An old table is dropped and made again, empty. The whole setup of the database now happens in one step: all of it or none of it.
  - The note about hidden marks showed when no meter was chosen, when the dictionary was missing, and before the first scan. It also said "some" when all of them were hidden. Now it shows only when a meter (or plain stress) is chosen and its scan of those lines is on show. It says "one", "some" or "all" as it should, and under plain stress it doesn't mention a meter.
  - Results: self-test 757/757; harness all pass (`writer-marks/harness-results.txt`; render 9 shows the note when all marks are hidden, render 7 when one is). research/25 regression: 0 right→wrong. Against the last build, every column but the timing is identical, and both 40-line passages are identical in 7 meters. Against research/25's frozen set, one more column differs, the plain-wording notes, which research/25a changed on purpose; the last build gives the same (`writer-marks/regression/results-review4.txt`). Speed: a 2,000-line poem with 200 marks is read and matched in about 37 ms (the limit is 50). Reading the poem takes 36 ms of that, the same as before; matching the marks takes about 1 ms.
- **Review-4 follow-up** (2026-12-04): skeptics broke the fourth review's fixes, with 30 failing cases (`writer-marks/review5-before-0afef49.txt`). All fixed. In plain words:
  - Telling refrain copies apart by the lines around them still moved marks to the wrong copy. It happened with a chorus at the end of a poem, a stanza added or deleted above, a copy edited, twins side by side retyped one key at a time, and a copy cleared and then another edited. Now, while the file is open, marks follow the editor's own edits, and no matching is done at all (see "While the file is open" above). When the file opens, a mark goes back only where it is certain; anything else is dropped. The two sentences above that said marks "never move to another line" and that changing another copy "doesn't move a copy's marks" were not true before this fix. They have been replaced with the rules as they are now.
  - A meter choice could still land on a new poem, and one unsure choice stopped the others keeping up. Now each choice is judged on its own. A choice whose poem is gone (heading renamed, poem deleted) goes at once. One edit that both revises a poem's first line and adds a poem of the same name above it can't be told apart, so that choice is dropped, never moved. Known limit, as before: this keeping-up only happens while the panel is open. When a file opens, a choice is still found by its poem's first line, or else by its place. (Review 5, below, removed this limit and made the second rule strict.)
  - The note about hidden marks could show for a moment after a click, before the rescan. Now it counts only marks the scan on show has already seen.
  - Two gaps found while testing this, both fixed: an edit the app couldn't follow (it never should happen) could have wiped every mark from the database; now the marks are read back from it instead. And deleting the last marked line was only stored when you left the file; now it is stored a second later.
  - Results: self-test 784/784; harness 95 checks, all pass, renders unchanged (`writer-marks/harness-results.txt`). The same repros run on the code before the fix: 30 fail. research/25 regression: 0 right→wrong. Against the last build, every column but the timing is identical, and both 40-line passages are identical in 7 meters. Against the frozen set, only the plain-wording column differs, as before (`writer-marks/regression/results-review5.txt`). Speed: a 2,000-line poem with 200 marks (100 on refrain copies) opens in about 36 ms (the limit is 50), and an edit moves 200 marked lines in well under a millisecond. ENCRYPTION-READY: OK. No database migration: the marks table is made again, empty, in one step, so marks from earlier test builds are dropped.
- **Review 5** (2026-12-04, the round-4b re-check of the follow-up; your rule from that day: a mark or a meter choice may be lost, but must never show on a line or poem you didn't choose it for). 5 findings, all fixed. Before the fix, the repros failed on `47d6383` (marks moved to another copy in 5 of 6 outside-edit cases; a `<br>` mark moved to another part; open took 71 ms). In plain words:
  - **Marks could move to another copy after a change in another program.** When the file opened, copies were matched by their neighbours one at a time, and a copy that didn't fit could fall back to its number. Now the rule above ("When the file opens") is strict, one line's words at a time: if the number of copies changed, or any copy can't be told apart by its neighbours, every mark on those words is dropped.
  - **The comments in the code and this plan claimed more than was true.** They now say exactly what can be lost and where a mark can land (above), and claim nothing a test broke.
  - **A line broken with `<br>` under a comment:** a comment opened above could show a different part of the line with the first part's mark. Each part is now kept with the comment state it starts in, so the mark is hidden instead, and shows again when the comment is closed.
  - **Meter choices now follow your edits all the time, with the panel open or closed.** Each choice is kept with its poem's heading line and first verse line:
    - change or delete the heading line, and the choice goes;
    - type inside the first line (a revision), and the choice stays; the first line stored with it is updated a second later;
    - any other edit to the first line (joining it to another line, deleting it) drops the choice;
    - a poem of the same name pasted between the heading and the first line: the choice follows the first line, to the poem it was chosen for. With a heading of another name, or if the old first line is no longer a first line, the choice is dropped.
    - (Review 6 found this was not true for the choice for the lines above the first heading, or for a document with no headings: that choice stayed with whatever lines were there. Fixed in review 6, below.)
  - **When a file opens, a meter choice goes back like this:** to the poem of its name whose first line is the one stored, if exactly one has it (a first line is stored only when no other poem of the name has it). Otherwise to its old place, but only if the number of poems with that name is the same and none of the others' first lines changed. Otherwise it is dropped. So two poems of the name with the stored first line (B-P6) drop it. (Review 6 changed this; see below.)
  - **No unchecked store on open:** opening a file, or leaving one within a second of an edit, first brings the stored forms up to date with the text, then writes. A choice is never written from before an edit.
  - **What a meter choice can still lose:** a choice whose heading you changed, even if you change it back (and undo doesn't bring it back); a choice whose first line was joined to another line or deleted; after a change in another program, a choice whose poem can't be found by its first line and whose name's poems changed in number or first lines.
  - **Speed:** the text is now read once when a file opens, and that one reading is shared. Reading it is faster too: steps that only matter for markup, character references, tabs or doubled spaces are skipped on lines that have none. The result is exactly the same as before (checked byte for byte on 138 files and a test text full of markup). A 2,000-line poem with 200 marks and a meter choice: opening it holds the main thread 13 ms (was 71 to 74); leaving it within a second of an edit, 15 ms (was 37). The limit is 50. Reading the poem alone: 11 ms (was about 35). (Review 6: these numbers held only for a file in plain ASCII. One ’ made it three times slower. Fixed; see below.)
  - Results: self-test 832/832 (46 new review-5 checks, `BeatReview5Checks.swift`); harness 115 checks, all pass (`review6.swift` holds the model-level review-5 repros); research/25 regression against `47d6383`: 0 right→wrong, every column but the timing identical, both 40-line passages identical in 7 meters (`writer-marks/regression/results-review6.txt`); timing in `writer-marks/timing/results.txt`; ENCRYPTION-READY: OK (the two new stored fields, a line's number of copies and a hash of the other same-named poems' first lines, are in the folder's database only). All app sources typecheck.
  - The database: the marks table gains a column (how many lines had the words), so it is made again, empty, as before: marks from earlier test builds are dropped. The choices table gains a column, added in place; choices made before it are placed only by their first line.
- **Review 6** (2026-12-04, the check of review 5's fixes). The checkers found 5 problems (one of them twice). All 5 are fixed; for one, a narrow case is left and written down. In plain words:
  - **The meter for the lines above the first heading (or for a document with no headings) could show on a new poem.** It stayed with whatever lines were above the first heading. So if you typed a heading above your poem and then a new poem above that, the new poem got the meter. The same happened when another program made that change, and when you deleted an intro and typed a new one. Now this choice follows your edits like any other. It stays with the first verse line above the first heading. Typing inside that line keeps it. Deleting the line or breaking it in two drops it. While a heading is above it, or a comment hides it, the choice doesn't show (undo brings it back). When the file opens, the choice goes back only if the first line there has the words it was stored with. A meter chosen for an empty document shows on the poem you write next, as long as the document has no headings.
  - **Two drafts with the same heading and the same first line, swapped in another program:** the meter moved to the other draft. "The same first line" also covered lines that differ only in case, punctuation, or after 80 letters. Now the app stores a fingerprint of every other poem with that heading, all of its lines, not just the first. When the file opens, a meter goes back to its old place only if those other poems are exactly as before, and its own poem kept its first line or the rest of its lines. Otherwise it goes by its stored first line, or it is dropped.
  - **The docs claimed more than the code did.** This plan and the code said a mark never lands on a line you didn't mark. Probes broke that. An old version kept in a comment, uncommented in another program, got the mark from the same words in the version you marked. Two verses' first lines swapped in another program moved a chorus mark to the other chorus. I made the rule stricter, not just the words: a mark now needs its line's words, both neighbours and its place among the copies (see "When the file opens"). The docs now say exactly where a mark or a meter can still land where you didn't set it: only when the file opens, and only where the file can't tell the difference.
  - **A poem copied above itself in another program, with the original's first line revised:** the meter went to the copy. Now, when a meter goes back by its first line, it is dropped if another poem with that heading shares a line with that poem. One case is left, and it is written down: a one-line poem copied, and the original's only line revised. They share no line, so the meter goes to the copy, the poem whose words match what was stored.
  - **Speed held only for plain ASCII.** One ’ anywhere in the file made reading it three times slower: 35 ms instead of 11, and the 50 ms limit failed. The cause: the text was cut into lines through NSString, and one character outside ASCII made every line slow to handle. Now the lines are cut from the text's UTF-8 bytes. Two more fixes help heavily marked-up poems: two patterns are made once, not once per line, and a slow text search is replaced by a byte search that gives the same answer. The output is byte for byte the same as before on two random test sets (every kind of line break, emoji, markup). A 2,000-line poem with 200 marks, time on the main thread to open it, and to leave it within a second of an edit: plain ASCII 6 and 8 ms (was 13 and 14); one ’ 6 and 8 ms (was 52 and 47); a ’ and a — in every stanza 8 and 9 ms (was 55 and 50); every line marked up 34 and 35 ms (was about 57); handed over as the editor hands it 9 and 9 ms. The limit is 50.
  - **One case in the checkers' probes I judged not a problem (T12):** two poems with the same heading; you delete the heading between them, then paste a new poem with that heading above the first. The second poem's lines now belong to the first poem, so they show its meter. That is the poem you chose the meter for, with lines joined to it. A meter is for a whole poem, including lines you add or join.
  - **What you might notice:** the meter for the lines above the first heading (or for a document with no headings) is now dropped more often, the way it is for a poem under a heading. Typing a new stanza starting right at the beginning of the first line, or deleting the first stanza, drops it. Pick it again. Marks also come back less often after a change in another program: a mark goes when a line next to it changed.
  - Results: self-test 872/872 (39 new review-6 checks in `BeatReview6Checks.swift`, plus one; four older checks changed to the stricter rules: R3-4, R5-1 O8, a review-4 check about clearing a document, and the B-P6 note); harness 126 checks, all pass (`review7.swift` holds the model-level review-6 repros; older mark checks pick the meter again where review 6 now drops it); the checkers' repros T1, T1b, T1c, T1c-kit, T1e-kit, T2, T2-punct, T2-80, T6, K1, K1b, K2, K4, O8 and B-P6-outside all pass; research/25 regression against `47d6383`: 0 right→wrong, every column but the timing identical, both 40-line passages identical in 7 meters (`writer-marks/regression/results-review7.txt`); timing in `writer-marks/timing/results.txt`; ENCRYPTION-READY: OK (the new fingerprints are kept in the folder's database only). All app sources typecheck.
  - The database: no new table or column. A meter stored by review 5 has a shorter fingerprint, which never matches now, so it goes back by its first line or is dropped.
- **Next:** another review round of these fixes, then the driven test in the app once the branch is merged.
- **One older check now fails, and it already did before this change:** the app-level probe's "cursor on line 3: the list stays near the top" wants the list scrolled less than 60 points. It was 65 at the last commit before this work (research/25a's longer notes made the rows taller) and is 80 now (the footer's new line makes the list a little shorter). The panel still centres the cursor's line, as designed; the check's limit is out of date.

### Detection wired (2026-12-04, branch `detect-wire`)
Your decision (DECISIONS 2026-12-04): **"Only when confident."** research/27 passed, so the beat view now uses it.

**What you see when you haven't chosen a meter for a poem:**
- **When Marginalia is sure:** the stanza shows beats in the meter it found. A note above the lines says so: "Marginalia thinks this poem is in iambic pentameter (5 beats a line). This is its suggestion, not your choice. Choose a meter above to change it." Under it is why (for example "4 of 6 lines read as iambic on their own…"). A **Use this meter** link keeps it as your own choice for the poem. Then it is stored like any choice you make.
- **When it isn't sure:** each word's own stress, with no beats. The note says Marginalia isn't sure and gives the reason ("The lines don't keep one steady pattern of light and strong syllables."). Then it says you pick: choose a meter above to see beats.
- **A title line** above the poem, with a blank line after it ("Canto I", "Ulysses"), is shown in plain stress. The verse below it is shown in the meter.
- **Your stress marks** work under a suggested meter exactly as under the same meter chosen. The beats re-fit around them. The footer's note about marks a meter leaves out still shows when it should.

**The rules:**
- **Your choice always wins.** With a choice, detection doesn't run.
- **A suggestion is never stored:** not in the folder's database, not in preferences, nowhere. It is worked out again from the text. Choose "Choose the meter…" again and the suggestion comes back.
- **What it reads:** the poem's opening (its first 40 verse lines, with blank lines kept as stanza breaks), not the lines on show. So the suggestion doesn't change as you move through a long poem. The stanza on show is then scanned in the meter found.
- **When it runs again:** each call is kept in memory by the opening's words. Typing further down, typing in another poem, or moving the cursor doesn't run it again. Any change to the opening does. Opening another file empties the memory.
- **Off the main thread,** like the scan: 150 ms after you stop typing or moving.

**Code:** `MarginaliaKit/BeatSuggest.swift` (the poem's opening, the reading, the in-memory cache, and the scan with the suggestion and your marks). `BeatModel` and `BeatView` use it. research/27's detection code in `Scansion.swift` is unchanged (not one byte).

**Tests:**
- Self-test: 929/929, all pass. 30 checks are new, in `BeatDetectChecks.swift`: a sure poem shows the suggestion and nothing is stored; free verse shows plain stress and why; a choice stops detection; clearing it brings the suggestion back; marks under a suggestion; a title line in plain stress; and the cache (an edit past the opening, an edit in another poem, an edit inside the opening). Development lines only, never research/27's test set.
- A harness drives the real panel model: `research/probes/beat-view-app/detect/` (`run.sh`; results in `results.txt`). 20 checks, all pass. The older marks harness (`writer-marks/`) still passes all 126; one of its checks now expects the suggestion where it expected an empty panel.
- Speed: detection plus scan of a 40-line poem, in the background, slowest 140 ms (the limit is 250). Opening a 2,000-line poem with 200 marks holds the main thread 6 to 34 ms, as before (the limit is 50). With the panel open, opening a 2,000-line poem holds it under 10 ms; detection runs in the background.
- research/27: the calls are identical on all 120 test passages (verdict PASS, as frozen). research/25 regression: 0 right→wrong on every set.
- The app-level probe (`research/probes/beat-view-app/run.sh`) gives the same two failures as at `c1281f3`, before this change: the out-of-date scroll limit (above), and "Ode.md edited and saved in Marginalia keeps its meter". Nothing new fails.

## Defaults I'll use unless you say otherwise
- **Review runs only when you ask** (⌘; or the toggle). It does not trigger on its own at the end of a paragraph yet. SPEC question 4 stays open for line editing.
- SPEC questions 2, 3 and 5 don't come up until fiction, examples and Phase 2.
- One window, one file open at a time (as in the SPEC).

## Signing: settled 2026-11-29
You approved option (a). **"Marginalia Local Signing"** is a self-made code-signing certificate in your login keychain, valid 10 years. bundle.sh signs every build with it. macOS now identifies the app by that certificate, not by each build, so permissions (such as ExtSSD access) carry over between rebuilds.

You allowed codesign to use the key once ("Always Allow"), and rebuilds have signed silently since. If the certificate ever goes missing, bundle.sh falls back to throwaway signing and prints a warning. When you get an Apple developer team ID, switching to it is a one-line change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-29 | First plan, after your go-ahead to build |
| 0.2 | 2026-11-29 | Slice 2 (Essay Review) done and driven; signing certificate set up |
| 0.3 | 2026-11-29 | Slice 3 (claim inventory) done and driven |
| 0.4 | 2026-11-29 | Slice 4 probe: FAIL (42 of 42 contradictions false on Paine); not shipping as designed, options in research/18 |
| 0.5 | 2026-11-29 | Same-topic view probe (option b): FAIL with Apple embeddings, best 40% same-topic at half coverage (research/19); next = dedicated embedding model (needs a download) or stop |
| 0.6 | 2026-11-29 | Same-topic round 2 (bge-small, 128 MB): 66% same-topic / 13% unrelated at half coverage, close but under the 70/10 bar (research/19) |
| 0.7 | 2026-11-29 | Same-topic round 3 (Qwen3-Embedding 0.6B, 333 MB): 0% unrelated + 93% gold recall pass; 60% same-topic at half coverage misses 70 (research/19) |
| 0.8 | 2026-11-29 | Slice 4 built as "You also wrote about this": Qwen3-Embedding, cutoff 0.67, cross-file open + Back, vectors cached in app.sqlite; 94/94 self-test, driven test pass |
| 0.9 | 2026-12-04 | Phase D: meter detection wired into the beat view ("Only when confident"); a suggestion is never stored |
