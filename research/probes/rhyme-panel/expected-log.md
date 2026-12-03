# Rhyme panel expected list: how it was chosen (research/24) — 2026-12-03

**File:** `expected.tsv`: 40 query words, 96 common perfect rhymes, 80 common near or slant rhymes, 80 junk items.
**Written:** 2026-12-03, before any panel code. It's committed in the same commit as research/24.
**Labeller:** Claude, one labeller. Not a human linguist.

## Blindness
- I didn't read any Swift source under `marginalia-rhyme/app` or `marginalia/app`.
- I didn't run any Marginalia binary.
- I didn't open CMUdict, any word-frequency table or the Gutenberg ZIM.
- I read only `research/21-pronunciation-probe.md`, its hand-labelled pairs (`probes/pronounce/rhyme-pairs.tsv`), its rhyme labelling log, and DECISIONS.md.
- Everything below comes from my own knowledge of everyday English, in General American.

## Format
- Tab-separated. Header: `word`, `common_perfect`, `common_near_or_slant`, `must_not_show`.
- Lists are comma-separated with no spaces. `-` means none.
- All words are lower case (*december*, not *December*). Compare with case ignored.
- Apostrophes are kept (*love's*, *'nother*).

## The 40 query words
- **The 15 the brief named:** fire, love, light, time, heart, day, night, sea, stone, mother, river, morning, garden, silver, orange.
- **25 more, for spread:** rain, home, song, blue, cold, dark, sweet, cry, walk, month, purple, window, water, summer, shadow, golden, believe, forget, alone, remember, tomorrow, forgotten, discover, computer, umbrella.
- **Syllables:** 19 with one, 15 with two, 6 with three.
- **Parts of speech:** mostly nouns, plus verbs (love, cry, walk, believe, forget, remember, discover) and adjectives (blue, cold, dark, sweet, purple, golden, alone, forgotten; silver and orange are both).
- **Hard cases (no common perfect rhyme, so `-`):** month, silver, orange, purple, window, shadow. These test that the panel still gives useful near and slant rhymes when perfect runs dry.
- **Vowel-final queries** (day, sea, blue, cry): under the new slant rule (slant needs something after the vowel), these have no slant rhymes. Their near and slant items are all near.

## common_perfect (96 words)
- The first common words an ordinary writer reaches for. Not rare words, not poetic-only words.
- Each is **perfect** under research/21's definitions: the tails match and the words aren't identical.
- I left out homophones, which go in the identical group: *mourning* for morning, *see* for sea, *thyme* for time.
- I left out pairs that writers call rhymes but the definitions don't:
  - *water / otter*: in General American the vowels differ (the "caught" vowel vs the "cot" vowel).
  - *garden / burden*, *heart / hurt*: the vowel after the stress differs (*ar* vs *ur*).
- **Fewer than 3** where the common ones run out: morning, garden, water, golden, tomorrow, umbrella (2 each).
- Some are plain function-like words (*you*, *me*, *own*, *yet*, *other*). They're in because writers really use them (*blue / you*).

## common_near_or_slant (80 words): the hand class of each
"Matching group" in research/24 means the class below. 56 near, 24 slant.
- **Near:** same tail vowel, what follows differs.
- **Slant:** what follows the tail vowel is the same and not empty, but the vowel differs.

| Query | Item 1 | Item 2 | Note |
|---|---|---|---|
| fire | tired: near | power: slant | *power* shares the final *-er* after a different vowel |
| love | move: slant | prove: slant | the example in the brief |
| light | life: near | side: near | |
| time | mine: near | line: near | research/21's own example (*time / mine*) |
| heart | hard: near | dark: near | |
| day | made: near | name: near | vowel-final query |
| night | ride: near | late: slant | |
| sea | deep: near | dream: near | vowel-final query |
| stone | home: near | gone: slant | |
| rain | same: near | came: near | |
| home | alone: near | come: slant | |
| song | gone: near | young: slant | |
| blue | moon: near | soon: near | vowel-final query |
| cold | soul: near | wild: slant | |
| dark | heart: near | start: near | |
| sweet | sleep: near | need: near | |
| cry | time: near | night: near | vowel-final query |
| walk | rock: slant | clock: slant | General American keeps the two vowels apart |
| month | once: near | tenth: slant | |
| mother | lover: near | father: slant | |
| river | silver: near | forever: slant | |
| morning | dawning: near | boring: near | |
| garden | bargain: near | warden: slant | |
| silver | river: near | shiver: near | |
| orange | porridge: near | storage: near | |
| purple | circle: near | turtle: near | |
| window | widow: near | pillow: near | |
| water | quarter: near | matter: slant | |
| summer | number: near | slumber: near | |
| shadow | shallow: near | meadow: slant | |
| golden | stolen: near | frozen: near | |
| believe | need: near | live: slant | *live* is slant in both its forms (*lɪv*, *laɪv*) |
| forget | instead: near | said: near | |
| alone | home: near | gone: slant | |
| remember | tender: near | number: slant | |
| tomorrow | follow: near | narrow: slant | |
| forgotten | bottom: near | written: slant | |
| discover | other: near | over: slant | |
| computer | future: near | later: slant | |
| umbrella | yellow: near | vanilla: slant | |

## must_not_show (80 items)
Each is plausible junk: it rhymes or nearly rhymes with its query, and a big pronouncing dictionary may well contain it. None is an everyday lower-case word.
- **Names of people (40):** maguire, dwyer, dwight, bart, mae, mcknight, malone, joan, jane, duane, jerome, wong, hugh, gould, clark, marc, pete, nye, falk, dunn, wilbur, florence, lawrence, merkel, lindo, walter, sumner, holden, walden, steve, genevieve, brett, chet, capone, sloan, darrow, grover, luther, stella, cinderella. (*florence* and *walden* are also places; each item is counted once.)
- **Places (8):** lyme, rome, crete, corning, jordan, colorado, groton, dover.
- **Possessives (24):** love's, light's, time's, heart's, night's, song's, cold's, talk's, month's, brother's, river's, giver's, morning's, garden's, silver's, purple's, window's, water's, summer's, shadow's, member's, tomorrow's, cotton's, computer's.
- **Abbreviations and letters (5):** usa, c, nbc, q, fbi. (*c* sounds the same as *sea*, so it would land in the identical group.)
- **Clitics (2):** 'nother, 'member.
- **Non-standard spelling (1):** luv.

40 + 8 + 24 + 5 + 2 + 1 = 80, counted with grep on the `must_not_show` column.

## Risks I can see now, before any code
These are kept on purpose. The panel is judged by what writers expect, not by what a dictionary happens to say. Any miss they cause is explained in the results, not excused.
- **again** (for rain) is perfect only if the index has the *ə-ˈgān* form. Merriam-Webster lists it. If the index has only *ə-ˈgen*, it's slant and counts as a miss.
- **tomorrow, window, shadow:** research/21 finding 6 says some last syllables carry an uneven secondary-stress mark. If an *-ow* ending carries one, the tail shrinks to that last vowel, and *sorrow / borrow / follow / narrow / widow / pillow / meadow / shallow* stop matching. I didn't check which way the dictionary marks these.
- **december, september:** these are capitalised words. A name filter that drops capitalised words would drop them. They're expected, so the filter has to keep months (and days of the week).
- **fire** has a one-syllable and a two-syllable form. *desire, higher, wire* are perfect and *tired* is near with either.
- **The vowel in caught vs cot:** *walk / rock*, *walk / clock* and *water / matter* are slant only while those two vowels are kept apart, as in General American dictionaries.
- **One labeller.** research/21 had two blind labellers per list. This list had one. A second blind labelling of the classes before the frozen run would make it stronger.

## Count (command run on `expected.tsv`)
```
$ awk -F'\t' 'NR>1{rows++; if($2!="-") p+=split($2,a,","); else dash++; n+=split($3,b,","); j+=split($4,c,",")} END{print rows, p, dash, n, j}' expected.tsv
40 96 6 80 80
```
40 queries; 96 common perfect rhymes (6 queries have none); 80 near or slant; 80 junk.
