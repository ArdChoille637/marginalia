# Sprite assets and public-domain corpus audit — 2026-11-26

Design-phase audit for ROADMAP prep items 3 and 4. The data comes from primary sources and was processed with shell tools only (no Python). Raw tables:
- [data/lpc-slot-coverage.tsv](data/lpc-slot-coverage.tsv): every LPC slot.
- [data/se-pd-filter.tsv](data/se-pd-filter.tsv): every Standard Ebooks title with a verdict.

## 1. Universal LPC Spritesheet generator (ULPC)

**Source:** `CREDITS.csv` from `LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator` on GitHub. It has 13,915 asset rows, and all of them parsed.

**Rule** (DECISIONS, sweep F): use a part only if its license list **includes CC0 or OGA-BY 3.0**. Most parts are multi-licensed (e.g. "OGA-BY 3.0, CC-BY-SA 3.0, GPL 3.0"), so we take the OGA-BY grant and ignore the others.
- OGA-BY is CC-BY 3.0 without the anti-DRM clause, so it's App-Store-safe.
- It still requires **attribution**.
- Parts that are CC-BY-SA, GPL or plain CC-BY only are left out.

| | Rows |
|---|---|
| All assets | 13,915 |
| **Usable (CC0 or OGA-BY)** | **11,628 (84%)** |
| of which CC0 | 1,011 |

### Coverage by slot (usable / total)

**Bodies**
- `child`, `teen`, `female`, `male`: 15/15 each ✅
- `muscular`, `pregnant`: 0/15 ❌
- `skeleton`, `zombie`: fully covered ✅

**Heads**
- `human`: 135/150 ✅
- Animal and fantasy heads are mixed: lizard, mouse, orc, rabbit, rat, goblin ✅; wolf, pig, sheep, minotaur, troll ❌.
- Faces (expressions): 156/156 ✅ for per-head faces; 0/52 for "global" faces.

**Hair:** 106 styles; about **60 are fully usable** and about 46 aren't usable at all. Every *category* has at least one usable style:

| Category | Usable styles |
|---|---|
| Short | buzzcut, plain, page, curly_short, cowlick, flat_top_* |
| Shoulder | bob, lob, shoulderl/r, half_up |
| Long | long_straight, long_center_part, xlong, xlong_wavy, curls_large |
| Tied | long_tied, high_ponytail, ponytail2, braid, bangs_bun, princess |
| Textured | afro, natural, dreadlocks_*, cornrows, twists_*, jewfro |
| Balding | balding |

Excluded families: all `spiked*`, `messy1–3`, `parted`/`parted2`, `bangs*`, `pigtails*`, `mop`, `pixie`, `ponytail`, `long`, `loose`, `swoop`, `unkempt`.

**Facial hair (beards):** 135/210 ✅

**Torso:** clothes 1,291/1,350
- ✅ longsleeve, shortsleeve, sleeveless, tunic, blouse
- ❌ corset, robe, vest
- ✅ aprons, armour, chainmail, waist sashes
- jacket: 48/72

**Dress:** 98/105 ✅ · **Cape:** 40/40 ✅

**Legs:** nearly all ✅ (pants 31/43, pantaloons 30/45)

**Feet:** boots, shoes (90/120), sandals, socks ✅ · slippers, hoofs ❌

**Hats:** 1,485/1,725
- ✅ cloth, headband, helmet, pirate, visor, accessory, holiday
- ❌ **formal** (top hats etc.), **magic** (wizard hats)

**Face extras**
- glasses 60/210
- monocle ❌
- eyepatches 150/210
- earrings ✅, masks ✅

**Other:** neck 398/458 · shoulders ✅ · weapons 279/417 · shields ✅ · wings, tails ✅ · **wheelchair 2/2 ✅**, **prosthesis 32/32 ✅** · wounds 0/80 ❌

**Gaps that matter for a 19th/20th-c. PD-adjacent fiction palette:**
- formal hats (top hat, bowler)
- robes and vests
- monocles
- a muscular/heavy build

Options:
- (a) leave the value out of the vocabulary;
- (b) map it to the nearest usable part (vest → open jacket);
- (c) draw the missing parts ourselves later and release them CC0.

v0.1 vocabulary uses (a)/(b).

**Attribution duty:** the app ships a generated **Credits** screen listing the authors of every OGA-BY part actually bundled. It's built at build time from the CREDITS.csv rows of bundled files. CC0 parts are credited too, as courtesy.

**Format:** 64×64 frames, with walk/idle/spellcast rows, layered PNGs. These composite cleanly in SwiftUI `Canvas` with `.interpolation(.none)`.

## 2. Kenney (all CC0)

Every page below states **CC0**. Asset counts are from kenney.nl, fetched 2026-11-26.

| Pack | Assets | Use in Marginalia |
|---|---|---|
| **Roguelike Characters** | 450 | Layered 16×16 pixel character parts (body, hair, clothes, gear). **"Tiny" sprite mode** and fallback for any LPC gap. |
| Tiny Town | 130 | 16×16 setting tiles: village, street, houses, fields |
| Tiny Dungeon | 130 | 16×16 interior/underground setting tiles |
| 1-Bit Pack | 1,078 | 16×16 monochrome tiles and props; good for the High-contrast theme |
| Pixel Platformer | 200 | backup backdrop tiles |
| Modular Characters | 425 | **vector**, not pixel; not used |
| Toon Characters 1 | 270 | vector; not used |

**Decision proposal:**
- LPC (64 px) is the default character style.
- Kenney Roguelike Characters (16 px) is an optional "tiny" style.
- Scene backdrops use Kenney 16 px tiles drawn at 4× (64 px) behind LPC sprites.

The two styles don't mix inside one storyboard.

## 3. Standard Ebooks: date-filtered title list

**Source.** The OPDS/Atom feeds now require a patron login (401). Instead we used SE's **public GitHub repos**, one per book: 1,548 book repos. For each, we read `src/epub/content.opf`:
- `schema:genre`
- `schema:wordCount`
- author/translator `dc:creator`/`dc:contributor`
- their Wikipedia `schema:sameAs` links

We resolved those links to Wikidata IDs, following redirects, with every link resolved. From Wikidata we took **P570** (death year: latest among authors + linked translators) and **P577** (earliest publication year).

**Filter:** published ≤1930 AND every author and translator died ≤1955.

| Verdict | Fiction | Nonfiction | Poetry | Total |
|---|---|---|---|---|
| **PASS** | 602 | 76 | 18 | **696** |
| CHECK | 359 | 101 | 43 | 503 |
| FAIL | 299 | 39 | 11 | 349 |

**PASS** is about **76 M words** (fiction 65 M, nonfiction 9 M, poetry 1.6 M).

**FAIL:**
- 339 titles fail on a death after 1955 (e.g. Wodehouse 1975, Christie 1976, Dos Passos 1970, Giles's *Art of War* translation 1958).
- 34 fail on a Wikidata publication year after 1930. These are probably later-edition dates, but they stay out (conservative).

**CHECK** (data missing, not a known failure):

| Reason | Titles |
|---|---|
| Wikidata has no publication year (deaths OK) | 377 |
| Translator with no Wikipedia link | 48 |
| Both of the above | 35 |
| Missing death year | 34 |
| Other | 9 |

The 377 are almost certainly fine: SE only publishes works that are public domain in the US, i.e. published before 1931. They still need a publication year from another source (the SE colophon or LoC record) before shipping. Expected usable after the CHECK pass: **~1,000–1,100 titles**, which matches the ~1,300 estimate in the earlier sweep before the death filter.

**Essays/oratory are thin:** 76 PASS nonfiction titles, plus some CHECK. Essay-mode exemplars will lean on these plus the speeches and essays inside the "Shorts" collections. Sweep §C flagged this; it's still true.

**Not yet done:**
- the rule-of-the-shorter-term review for EU/UK/AU/CA (Claude Science Q3.2);
- the posthumous-publication check;
- spelling modernization noted per title (SE modernizes; we keep SE's text as is).

## 4. Michael's own EPUB/PDF books (checked 2026-11-26)

We read local metadata only. Author names, never titles or file paths, were the only thing that could go to Wikidata, and none had to: every case was settled from the file's own metadata plus the SE table.

**Pass the filter as texts:**

| Text | Your edition | Clean CC0 source |
|---|---|---|
| *The Great Gatsby* (1925; Fitzgerald d. 1940) | | SE PASS |
| *Walden* (1854; Thoreau d. 1862) | B&N 2003, with a copyrighted Levin introduction | SE PASS |
| *On the Origin of Species* (1859; Darwin d. 1882) | NAL/Penguin, with a copyrighted Huxley introduction | SE PASS |
| *Crime and Punishment*, Garnett translation (1914; d. 1946) | B&N; translator not confirmed from file metadata | SE PASS |
| *War and Peace*, Maude translation (1922–23; translators d. 1938/39) | eBooksLib; translator not stated | SE (hand-checked) |

**Fail:**
- All the post-1930 books, e.g. Salinger, Orwell (novels 1934–49), Golding, Burgess, Steinbeck, Sagan, Dawkins, Feynman, Hawking, Lewis, Sapolsky.
- Modern translations: Pevear, MacAndrew, Kaufmann.
- *The Art of War* (Giles, d. 1958).
- Seldes, *The Facts Are* (1942).

**Uncertain, left out:**
- *Race Suicide* (Iseman, 1912). Death year unknown, and the subject (eugenics) makes it a poor style exemplar anyway.
- The 86th Infantry Division history scan. Wartime unit history; author and notice status unknown.

**Result:** every passing text already has a **clean SE edition**. The bundled corpus should use the SE files, not your copies, because your editions carry copyrighted introductions, notes, and publisher packaging. Your books add no new titles. They do confirm that the filter keeps books you actually read and care about (Gatsby, Walden, Darwin, Dostoevsky, Tolstoy).

The rest of your library can still be a **private, local-only reference shelf** later, if you want: never bundled, never shown as exemplars.
