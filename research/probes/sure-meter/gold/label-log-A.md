# research/27 labeller A — labelling log — 2026-12-04

**Blind material. Keep out of the repo until the freeze. Labeller B: don't open this file or `label-A.tsv`.**

## Not blind (read this first)
I also picked the passages (see `extraction-log-A.md`), so I saw the works' names, the books and the planner's guessed meter for each work. The plan says labellers must not see those. **My labels are not blind labels.** I labelled each passage by reading its lines aloud in my head and counting the strong beats, and I wrote the beat pattern I heard into each reason. But I can't un-know the works. Labeller B's labels are the blind ones; where A and B differ, the reconciler should weigh that.

## How I labelled
- **Used only:** the passage text in `passages.tsv` and the label rules in research/27 ("What a passage is", "Labelling").
- **Didn't use:** any scanner, any binary, Swift source, CMUdict, or any published scansion or description of a work's meter.
- **For each passage:** kind (`iambic`, `trochaic`, `anapestic`, `dactylic`, `common`, `free` or `mixed`), beats per line (`4/3` for common metre, `free` for free verse, `-` for mixed), at most one alternate (`family:beats`), and a one-line reason showing the beats.
- **Rules applied:** feminine endings, headless lines, swapped feet and half-lines dropped onto the next printed line don't change the label. Common metre covers loose ballad metre with extra light syllables, in 4- and 8-line stanzas. I gave an alternate only where a second reading is just as standard.

## Counts (`label-A.tsv`, 120 rows)
| Kind | Passages |
|---|---|
| iambic | 19 (3 beats: 1; 4 beats: 6; 5 beats: 11; 7 beats: 1) |
| trochaic | 21 (4 beats: 9; 5 beats: 4; 8 beats: 8) |
| anapestic | 20 (2 beats: 2; 3 beats: 4; 4 beats: 7; 6 beats: 7) |
| dactylic | 20 (4 beats: 1; 6 beats: 19) |
| common | 21 |
| free | 18 |
| mixed | 1 |

- **Alternates:** 9 (p002, p012, p013, p017, p020, p061, p072, p077, p100). The plan's cap is 15 of 100.

## Passages the reconciler should look at
- **Two stanzas from free-verse works keep one regular meter, by my ear:**
  - **p070:** three long rhymed lines (aaa), steady da-DUM, 7 beats (the first line 6). I labelled it **iambic 7**.
  - **p110:** a rhymed quatrain of steady da-DUM x4 lines. I labelled it **iambic 4**.
  - Under the plan, a free-verse passage is replaced only if **both** labellers say so and the reconciler agrees.
- **One metrical-work stanza has no single beat count:** **p090**, rhymed da-DUM lines of 2, 3, 4, 5 and 6 beats all through. I labelled it **mixed**. Under the plan, a metrical passage labelled mixed is replaced.
- **Ballad stanzas (p012, p017, p020, p072, p077):** the odd lines often end on a light syllable and can be heard as 3 beats or (sung) 4. I labelled them **common** with alternate **iambic 3**. Some also have a rhymed run of 4-beat lines inside the stanza.
- **p013:** two-beat lines, some rising and some falling, plus two longer lines (3 and 4 beats). I labelled it **anapestic 2**, alternate **dactylic 2**. A strict reading could call it mixed.
- **p074:** elegiac couplets. The second line of each pair (the classical "pentameter") also carries 6 strong beats in English, so I labelled it **dactylic 6** and not mixed.
- **p002:** falling DUM-da-da lines that sometimes start with light syllables. I labelled it **dactylic 4**, alternate **anapestic 4**.
