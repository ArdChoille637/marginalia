# Reconcile log: rhyme panel check 2 (research/26), 2026-12-03

Output: [expected.tsv](expected.tsv), 40 rows plus a header (`word`, `common_perfect`, `common_near_or_slant`, `must_not_show`). Near and slant items are written `word:class`. The reconciler is a Claude agent. It isn't labeller A or B, and it doesn't change the panel.

## Inputs
| File | SHA-256 |
|---|---|
| `queries.tsv` | `159e1dbc663c26253166126d5d1c66b2432be50e866cd42407f716363c600b53` |
| `label-A.tsv` | `b4cf5ba5ab80d88fa5f0443a4f5863d420f8bcc81215ffb21c6af2334d868a2f` |
| `label-B.tsv` | `26d0825b0339861735148d276dd5b54473a7379458d7cfed5ae13e64c7ebe67d` |
| `label-A-log.md` | `f717a34b165337b6e5207c5a965816a3c89dbe5709986dc1e1894465d0f0b5ed` |
| `label-B-log.md` | `b17932f1515af2eec0f9d5d69a1901c28f19b7c5b6998e4af30835a1028ee6a5` |
| `cmudict.dict` | `81917843c7f44ce2b094ac63873c2c7a4cf802040792c455ba3ca406891c3d22` (same as research/21) |

Both label files have the same 40 ids and words as `queries.tsv`, in the same order.

## What I opened
- The two label files and their logs, `queries.tsv`.
- `research/26-rhyme-panel-check-2.md` (the bars and the reconciler's method).
- The definitions in `research/21-pronunciation-probe.md` (lines 15–23) and `research/24-rhyme-panel-check.md` (lines 28–45, with the 2026-12-03 amendment).
- `cmudict.dict`, only through grep and the awk checker below, for the 40 query words and the words the labellers listed. I didn't search it for rhymes.
- `/usr/share/dict/words` (it links to `web2`), with `grep -x`, case-sensitive, for each junk item.
- A directory listing of `research/probes/rhyme-panel/` (research/24's folder). I didn't open any file in it.

## What I didn't open
- Any Swift source under `/Volumes/ExtSSD/Claude/marginalia-rhyme/app` or `/Users/home/Claude/marginalia/app`. I ran no Marginalia binary.
- The common-word table, anything under `marginalia-build/data/wordfreq`, any `run-panel.tsv` or other panel output.
- `overlap-log.md`. It wasn't needed.
- Nothing in `/Users/home/Claude/marginalia`. No Python. Every step used awk, grep, sort and shell.

## Rules applied
The workflow's four reconcile rules:
1. **Perfect, near and slant:** keep every item both labellers listed. For near and slant the two classes must agree. If they differ, CMUdict settles the class under research/21's definitions.
2. **Top-up:** where agreement leaves a query with fewer than 2 perfect (and the query has common perfect rhymes) or fewer than 2 near or slant, add items one labeller listed that I judge obvious and common. Each is checked against CMUdict and logged as added-from-A or added-from-B.
3. **Junk:** the union of both lists, minus any item that is a lower-case entry in `/usr/share/dict/words` or appears in either labeller's expected columns for any query.
4. Never add an item neither labeller listed.

Plus research/26's "Checks first", run on every listed item before picking:
- every expected word must be in CMUdict;
- every class is checked against CMUdict and the definitions, over all pronunciations;
- a near or slant item is marked **variant-dependent** when its class changes with only the first pronunciation of each word.

**Definitions used** (research/21, with research/24's two changes and its amendment, as research/26 states):
- **Tail:** from the last vowel with stress 1 or 2 to the end; if none, from the last vowel. Stress digits are ignored in the comparison.
- **Identical:** the same word, or phone-for-phone the same with the main stress (1) on the same vowels. 2 and 0 aren't told apart.
- **Perfect:** same tail, not identical.
- **Near:** same tail vowel, but what follows it differs.
- **Slant:** what follows the tail vowel is the same, **and isn't empty**, but the vowel differs.
- **None:** anything else. The closest class over every pair of pronunciations counts.

### Where this differs from research/26's written method (stated, not hidden)
- **Caps.** research/26 says the reconciler picks "up to 3 common perfect, 2 common near or slant, and 2 junk items" per query. The workflow's rules 1 and 3 keep every agreed item and the whole junk union. So 10 queries have 3 near or slant items, and 33 have 3 or 4 junk items. No query has more than 3 perfect (no labeller listed more than 3). The bars are stated as fractions of N, so the larger N only changes the thresholds, which are in "Gold fingerprint".
- **One junk item dropped by judgement, not by rule 3's letter.** *thai* (A, for *butterfly*) passes rule 3: web2 has it only as capitalised *Thai*, and no labeller lists it as a rhyme. But research/26's judge rules say languages and nationalities are **OK**, not junk. Kept, it would be a must-not-show item the panel is right to show: research/24's *holden* error again. So it is dropped. This is the only junk item dropped.
- **Where the files are.** research/26 planned to keep the expected list outside the repo until the freeze, with only its hash committed. This workflow step writes and commits it in `research/probes/rhyme-panel2/`, beside the two label files that were already there. Keeping it out of development rests on research/26's rule that whoever changes the panel doesn't open the expected list or the labellers' files. This is recorded in "Gold fingerprint" too.

## The checker
An awk script in the session scratchpad (not in the repo) applies the definitions above to every pair of pronunciations and keeps the closest class. It also reports the class from the first pronunciation of each word only. It reads only `cmudict.dict`.

It reproduces every documented example: *tree / go* none, *billow / below* none, *insight / incite* perfect (not identical), *cereal / serial* identical, *walk / rock* perfect through *walk(2)* (slant on first pronunciations), *love / move* slant, *time / mine* near, *free / freed* near, *rainbow / snow* perfect, *window / snow* none.

```awk
# usage: awk -f cls.awk pairs.tsv cmudict.dict   (pairs.tsv: query<TAB>candidate)
function strip(s){ gsub(/[0-9]/,"",s); return s }
function isv(p){ return p ~ /[0-9]$/ }
function tstart(n,a,  i){ for(i=n;i>=1;i--) if(a[i] ~ /[12]$/) return i; for(i=n;i>=1;i--) if(isv(a[i])) return i; return 0 }
function ident(p,q,  n,m,a,b,i){ n=split(p,a," "); m=split(q,b," "); if(n!=m) return 0
  for(i=1;i<=n;i++){ if(strip(a[i])!=strip(b[i])) return 0; if(isv(a[i]) && ((a[i] ~ /1$/)!=(b[i] ~ /1$/))) return 0 } return 1 }
function rest(n,a,s,  i,r){ r=""; for(i=s;i<=n;i++) r = r (i>s?" ":"") strip(a[i]); return r }
function cls(p,q,  n,m,a,b,s,t){
  if(ident(p,q)) return 4
  n=split(p,a," "); m=split(q,b," "); s=tstart(n,a); t=tstart(m,b); if(!s||!t) return 0
  if(rest(n,a,s)==rest(m,b,t)) return 3
  if(strip(a[s])==strip(b[t])) return 2
  if(s<n && t<m && rest(n,a,s+1)==rest(m,b,t+1)) return 1
  return 0 }
BEGIN{ FS="\t"; nm[4]="identical"; nm[3]="perfect"; nm[2]="near"; nm[1]="slant"; nm[0]="none" }
NR==FNR { np++; Q[np]=$1; C[np]=$2; need[$1]=1; need[$2]=1; next }
{ line=$0; sub(/ #.*$/,"",line); w=line; sub(/ .*$/,"",w); sub(/\([0-9]+\)$/,"",w); if(!(w in need)) next
  pr=line; sub(/^[^ ]+ /,"",pr); cnt[w]++; P[w,cnt[w]]=pr }
END{ for(k=1;k<=np;k++){ q=Q[k]; c=C[k]
   if(!(q in cnt) || !(c in cnt)){ printf "%s\t%s\tunknown\tunknown\t-\t-\n", q, c; continue }
   best=-1; via=""
   for(i=1;i<=cnt[q];i++) for(j=1;j<=cnt[c];j++){ x=(q==c)?4:cls(P[q,i],P[c,j]); if(x>best){best=x; via=i"/"j} }
   f=(q==c)?4:cls(P[q,1],P[c,1])
   ps=""; for(j=1;j<=cnt[c];j++) ps = ps (j>1?" | ":"") P[c,j]
   printf "%s\t%s\t%s\t%s\t%s\t%s\n", q, c, nm[best], nm[f], via, ps } }
```

**Check results** on all 393 distinct (query, item) pairs the two labellers listed:
- All 393 are in CMUdict. None is unknown.
- Every perfect item is perfect. Every near or slant item is in the class its labeller gave. 0 mismatches, so nothing was dropped or reclassed.
- Junk items land in perfect (76), near (44) or slant (9) for their query, before the *thai* drop. None is identical or none.

## Agreement
"Both" means the same word for the same query, listed by both labellers. Jaccard = both ÷ union. Dice = 2 × both ÷ (A's count + B's count).

| Column | A listed | B listed | Both | A only | B only | Union | Jaccard | Dice |
|---|---|---|---|---|---|---|---|---|
| common_perfect | 94 | 93 | 83 | 11 | 10 | 104 | 79.8% | 88.8% |
| common_near_or_slant | 119 | 120 | 79 | 40 | 41 | 160 | 49.4% | 66.1% |
| must_not_show | 80 | 80 | 31 | 49 | 49 | 129 | 24.0% | 38.8% |

- **Class disagreements on shared near or slant items: 0 of 79.** CMUdict confirms all 79 classes.
- **"No common perfect rhyme" (`-`):** both labellers marked the same 7 queries: *pilgrim, angel, warmth, beautiful, entrance, spirit, minute*. 7 of 7 agree.
- Junk agreement is low because many names fit each query. Both lists were checked the same way, so the union is used (rule 3).

## Every disagreement and how it was settled
A disagreement here is an item one labeller listed and the other didn't. There were no class disagreements.
- **Perfect, 21 single-labeller items** (A 11, B 10). None is kept. Every query either had at least 2 agreed perfect items, or (*lady*, *mystery*) had 1 agreed and no single-labeller candidate, or had `-` from both. Rule 2 adds nothing to perfect.
- **Near and slant, 81 single-labeller items** (A 40, B 41). 11 are kept as additions (next section). 39 are not kept because their query already had at least 2 agreed items. The other 31 were candidates in a short query and weren't chosen; the reasons are with each query below.
- **Junk, 98 single-labeller items** (A 49, B 49). All kept by rule 3 except *thai*.
- Every item, with who listed it and what happened to it, is in the full table at the end.

## Additions (rule 2)
10 queries had fewer than 2 agreed near or slant items. *pray* had 0. All candidates are near or slant under CMUdict, as their labeller said. I added the fewest items that bring each query to 2. How I chose, in order:
1. **Obvious and common** to a writer, by my judgement.
2. **Closest by sound under the definitions:** the fewest phones changed in the tail.
3. If still tied, the **class the query doesn't have yet**, so both groups get tested.

| Query | Agreed | Added | From | Class | Why this one | Candidates not chosen |
|---|---|---|---|---|---|---|
| feather | forever:near | **gather** | B | slant | *never* (near, DH→V) and *gather* (slant, EH→AE) each change one phone; tie broken by class, since the agreed item is near. Both labellers chose an AE DH ER slant (A *rather*, B *gather*); *gather* is the noun/verb that sits at a line end and has one pronunciation | never (A, near), rather (A, slant), mother (B, slant: AH is further from EH) |
| hurricane | name:near | **came** | A | near | Tail EY N. *came* swaps N for M, nasal for nasal, the closest of the one-phone changes, and is very common | day (A, near: no coda), gale (B, near), wave (B, near) |
| paradise | eyes:near | **kiss** | A | slant | Tail AY S. *life* (near) and the slants all change one phone; tie broken by class (agreed item is near). Both labellers chose an IH S slant (A *kiss*, B *bliss*); *kiss* is the commoner word | life (A, near), bliss (B, slant), place (B, slant) |
| wake | late:near | **back** | A | slant | *wait* (near) would repeat *late*'s EY T. The slants all keep K; *woke* is *wake*'s own past tense, so a writer wouldn't use it. Both labellers chose a K slant; *back* is the commoner of *back* and *weak* | wait (A, near), weak (B, slant), woke (B, slant) |
| angel | danger:near | **stranger** | B | near | Keeps EY N JH and the unstressed last syllable, the same shape as the agreed *danger*. Both labellers chose EY N JH words | strange, change (A, near: drop the last syllable), cradle (B, near: N JH→D) |
| mystery | mastery:slant | **victory** | B | near | Tail IH S T ER IY. *victory* changes one phone (S→K) and keeps all three syllables; *misery* changes two (S T→Z) | misty, sister (A, near: drop a syllable), misery (B, near) |
| pray | — | **praise**, **grace** | A, B | near, near | Vowel-final tail EY, so slant is impossible and every near word adds one consonant. *praise* and *grace* also keep the R before the vowel (P R EY Z, G R EY S vs P R EY), and both are everyday words a writer pairs with *pray* | place, rain (A, near), faith, name (B, near) |
| beautiful | dutiful:near | **pitiful** | B | slant | Keeps the whole T AH F AH L and changes only the vowel. *useful* changes T AH→S; *true*, *you* keep only the vowel | true, you (A, near), useful (B, near) |
| glory | sorry:slant | **forty** | B | near | Tail AO R IY. *forty* adds one phone (T); *fury* changes one (AO→UH); tie broken by class (agreed item is slant). *more*, *before* drop the IY | more, before (A, near), fury (B, slant) |
| danger | angel:near | **avenger** | B | slant | *strange*, *change* (near) drop ER; *avenger*, *ginger* (slant) change the vowel; all one phone. Tie broken by class (agreed item is near). EH is nearer EY than IH is | strange, change (A, near), ginger (B, slant) |

**Totals:** 11 additions. 4 added-from-A (*came, kiss, back, praise*), 7 added-from-B (*gather, stranger, victory, grace, pitiful, forty, avenger*). 6 are near and 5 slant. None is variant-dependent.

**Left short:** *lady* (*shady*) and *mystery* (*history*) have 1 perfect item each. Neither labeller listed another perfect rhyme for them, and rule 4 forbids inventing one. Both labellers' logs note this.

## Junk (rule 3)
- Union: 129 items (31 listed by both, 49 by A only, 49 by B only).
- Dropped because they're a lower-case entry in `/usr/share/dict/words`: **0**. (Each labeller had already dropped its own: A *nye, blair, blake, rory, granger, naik, lori, mae*; B 20 items, listed in its log.) 30 items are in web2 only with a capital (*Hume, Boone, Clyde, Thai, …*); those pass.
- Dropped because they appear in either labeller's expected columns for any query: **0**.
- Dropped by judgement: **1**, *thai* (see "Where this differs" above).
- No item is a standard contraction. *'round*, *'kay* and *'cause* are leading-apostrophe clitics, which research/26's judge rules call non-words.
- Kept: **128**. All are in CMUdict: 75 perfect, 44 near and 9 slant for their query. 7 queries have 2 junk items, 18 have 3 and 15 have 4.

## Variant-dependent items
Near or slant items whose class changes with only the first pronunciation of each word. They still count (research/26).
- *wound / moon* near (via *wound(2)* W UW1 N D; none on the first pronunciations, W AW1 N D).
- *desert / heard* and *desert / earth* near (via *desert(2)* D IH0 Z ER1 T; none on *desert(1)* D EH1 Z ER0 T).

For information, the same is true of the perfect items *desert / hurt, dirt, alert* (through *desert(2)*). *wound / ground, found* are perfect on the first pronunciation.

Also for information (research/24's panel-only "main stress first" rule, not a definition): the perfect items for *butterfly*, *hurricane*, *paradise* and *lullaby* match only through a stress-2 tail, so the panel may mark them weak and list them after other entries. Labeller B noted this. It doesn't change any label.

## Result
| Column | Items | Queries with items | Bar (research/26) |
|---|---|---|---|
| common_perfect | **83** | 33 (7 are `-`) | ≥90% → **at least 75 of 83** in the top 15 perfect |
| common_near_or_slant | **90** (56 near, 34 slant) | 40 (30 with 2, 10 with 3) | ≥80% → **at least 72 of 90** in the top 15 of their hand-class group |
| must_not_show | **128** | 40 | **0** in the top 20 of any group |

3 of the 90 near or slant items are variant-dependent.

## Known limits
- "Obvious and common" is one Claude agent's judgement, as it was for the labellers. Two of the 11 additions were close calls on the tie rule (*wake*: *back* over *weak*; *paradise*: *kiss* over *bliss*).
- Agreement is not proof a label is right (research/21). The checker confirms classes, not commonness.
- *wound* and *desert*: both labellers chose rhymes through the second pronunciation of each. A writer who means the other sense may not call them rhymes.
- The junk list has 128 items, against the 80 that research/26's written cap of 2 per query allows. So the listed-junk bar is harder than planned.

## Full item table
Columns: query; column; item; who listed it; A's class (or "listed"); B's class; CMUdict class over all pronunciations (first-pronunciation class where it differs); outcome.

| Query | Column | Item | Listed by | A | B | CMUdict class | Outcome |
|---|---|---|---|---|---|---|---|
| w01 bloom | perfect | room | A+B | listed | listed | perfect | kept (agreed) |
| w01 bloom | perfect | doom | A+B | listed | listed | perfect | kept (agreed) |
| w01 bloom | perfect | tomb | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w01 bloom | perfect | gloom | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w01 bloom | near/slant | moon | A+B | near | near | near | kept (agreed, classes agree) |
| w01 bloom | near/slant | soon | A+B | near | near | near | kept (agreed, classes agree) |
| w01 bloom | near/slant | home | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w01 bloom | junk | hume | A+B | listed | listed | perfect | kept |
| w01 bloom | junk | khartoum | A | listed | - | perfect | kept |
| w01 bloom | junk | room's | B | - | listed | near | kept |
| w02 noon | perfect | moon | A+B | listed | listed | perfect | kept (agreed) |
| w02 noon | perfect | soon | A+B | listed | listed | perfect | kept (agreed) |
| w02 noon | perfect | tune | A+B | listed | listed | perfect | kept (agreed) |
| w02 noon | near/slant | room | A+B | near | near | near | kept (agreed, classes agree) |
| w02 noon | near/slant | food | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w02 noon | near/slant | sun | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w02 noon | near/slant | doom | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w02 noon | junk | calhoun | A | listed | - | perfect | kept |
| w02 noon | junk | boone | A+B | listed | listed | perfect | kept |
| w02 noon | junk | moon's | B | - | listed | near | kept |
| w03 lady | perfect | shady | A+B | listed | listed | perfect | kept (agreed) |
| w03 lady | near/slant | baby | A+B | near | near | near | kept (agreed, classes agree) |
| w03 lady | near/slant | crazy | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w03 lady | near/slant | ready | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w03 lady | near/slant | maybe | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w03 lady | junk | brady | A+B | listed | listed | perfect | kept |
| w03 lady | junk | o'grady | A+B | listed | listed | perfect | kept |
| w04 tide | perfect | side | A+B | listed | listed | perfect | kept (agreed) |
| w04 tide | perfect | ride | A+B | listed | listed | perfect | kept (agreed) |
| w04 tide | perfect | pride | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w04 tide | perfect | wide | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w04 tide | near/slant | time | A+B | near | near | near | kept (agreed, classes agree) |
| w04 tide | near/slant | night | A+B | near | near | near | kept (agreed, classes agree) |
| w04 tide | near/slant | made | A | slant | - | slant | not kept: 2 agreed already, rule 2 not triggered |
| w04 tide | near/slant | road | B | - | slant | slant | not kept: 2 agreed already, rule 2 not triggered |
| w04 tide | junk | clyde | A+B | listed | listed | perfect | kept |
| w04 tide | junk | mcbride | A+B | listed | listed | perfect | kept |
| w05 butterfly | perfect | sky | A+B | listed | listed | perfect | kept (agreed) |
| w05 butterfly | perfect | high | A+B | listed | listed | perfect | kept (agreed) |
| w05 butterfly | perfect | eye | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w05 butterfly | perfect | fly | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w05 butterfly | near/slant | light | A+B | near | near | near | kept (agreed, classes agree) |
| w05 butterfly | near/slant | night | A+B | near | near | near | kept (agreed, classes agree) |
| w05 butterfly | near/slant | time | A+B | near | near | near | kept (agreed, classes agree) |
| w05 butterfly | junk | fbi | A+B | listed | listed | perfect | kept |
| w05 butterfly | junk | thai | A | listed | - | perfect | **dropped**: nationality/language (judge rules: OK, not junk) |
| w05 butterfly | junk | dubai | B | - | listed | perfect | kept |
| w06 feather | perfect | weather | A+B | listed | listed | perfect | kept (agreed) |
| w06 feather | perfect | together | A+B | listed | listed | perfect | kept (agreed) |
| w06 feather | perfect | leather | A+B | listed | listed | perfect | kept (agreed) |
| w06 feather | near/slant | never | A | near | - | near | not chosen (see Additions) |
| w06 feather | near/slant | forever | A+B | near | near | near | kept (agreed, classes agree) |
| w06 feather | near/slant | rather | A | slant | - | slant | not chosen (see Additions) |
| w06 feather | near/slant | mother | B | - | slant | slant | not chosen (see Additions) |
| w06 feather | near/slant | gather | B | - | slant | slant | **added-from-B** |
| w06 feather | junk | merriweather | A | listed | - | perfect | kept |
| w06 feather | junk | grether | A | listed | - | perfect | kept |
| w06 feather | junk | weather's | B | - | listed | near | kept |
| w06 feather | junk | heather's | B | - | listed | near | kept |
| w07 grief | perfect | belief | A+B | listed | listed | perfect | kept (agreed) |
| w07 grief | perfect | relief | A+B | listed | listed | perfect | kept (agreed) |
| w07 grief | perfect | leaf | A+B | listed | listed | perfect | kept (agreed) |
| w07 grief | near/slant | peace | A+B | near | near | near | kept (agreed, classes agree) |
| w07 grief | near/slant | sleep | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w07 grief | near/slant | life | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w07 grief | near/slant | deep | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w07 grief | junk | o'keefe | A+B | listed | listed | perfect | kept |
| w07 grief | junk | sharif | A+B | listed | listed | perfect | kept |
| w08 wound | perfect | ground | A+B | listed | listed | perfect | kept (agreed) |
| w08 wound | perfect | found | A+B | listed | listed | perfect | kept (agreed) |
| w08 wound | perfect | round | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w08 wound | perfect | tuned | B | - | listed | perfect (first pronunciations only: slant) | not kept: 2 agreed already, rule 2 not triggered |
| w08 wound | near/slant | moon | A+B | near | near | near (first pronunciations only: none); **variant-dependent** | kept (agreed, classes agree) |
| w08 wound | near/slant | town | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w08 wound | near/slant | mind | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w08 wound | near/slant | wind | B | - | slant | slant | not kept: 2 agreed already, rule 2 not triggered |
| w08 wound | junk | 'round | A+B | listed | listed | perfect | kept |
| w08 wound | junk | lb | A | listed | - | perfect | kept |
| w08 wound | junk | calhoun | B | - | listed | near | kept |
| w09 thunder | perfect | under | A+B | listed | listed | perfect | kept (agreed) |
| w09 thunder | perfect | wonder | A+B | listed | listed | perfect | kept (agreed) |
| w09 thunder | perfect | plunder | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w09 thunder | perfect | asunder | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w09 thunder | near/slant | number | A+B | near | near | near | kept (agreed, classes agree) |
| w09 thunder | near/slant | hunger | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w09 thunder | near/slant | wander | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w09 thunder | near/slant | slumber | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w09 thunder | junk | misunder | A | listed | - | perfect | kept |
| w09 thunder | junk | gunder | A+B | listed | listed | perfect | kept |
| w09 thunder | junk | wonder's | B | - | listed | near | kept |
| w10 hurricane | perfect | rain | A+B | listed | listed | perfect | kept (agreed) |
| w10 hurricane | perfect | pain | A+B | listed | listed | perfect | kept (agreed) |
| w10 hurricane | perfect | chain | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w10 hurricane | perfect | train | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w10 hurricane | near/slant | came | A | near | - | near | **added-from-A** |
| w10 hurricane | near/slant | name | A+B | near | near | near | kept (agreed, classes agree) |
| w10 hurricane | near/slant | day | A | near | - | near | not chosen (see Additions) |
| w10 hurricane | near/slant | gale | B | - | near | near | not chosen (see Additions) |
| w10 hurricane | near/slant | wave | B | - | near | near | not chosen (see Additions) |
| w10 hurricane | junk | duane | A | listed | - | perfect | kept |
| w10 hurricane | junk | blaine | A | listed | - | perfect | kept |
| w10 hurricane | junk | shane | B | - | listed | perfect | kept |
| w10 hurricane | junk | spain | B | - | listed | perfect | kept |
| w11 paradise | perfect | ice | A+B | listed | listed | perfect | kept (agreed) |
| w11 paradise | perfect | nice | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w11 paradise | perfect | twice | A+B | listed | listed | perfect | kept (agreed) |
| w11 paradise | perfect | price | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w11 paradise | near/slant | eyes | A+B | near | near | near | kept (agreed, classes agree) |
| w11 paradise | near/slant | life | A | near | - | near | not chosen (see Additions) |
| w11 paradise | near/slant | kiss | A | slant | - | slant | **added-from-A** |
| w11 paradise | near/slant | bliss | B | - | slant | slant | not chosen (see Additions) |
| w11 paradise | near/slant | place | B | - | slant | slant | not chosen (see Additions) |
| w11 paradise | junk | bryce | A+B | listed | listed | perfect | kept |
| w11 paradise | junk | weiss | A+B | listed | listed | perfect | kept |
| w12 pilgrim | near/slant | grim | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w12 pilgrim | near/slant | wisdom | A+B | near | near | near | kept (agreed, classes agree) |
| w12 pilgrim | near/slant | kingdom | A+B | near | near | near | kept (agreed, classes agree) |
| w12 pilgrim | near/slant | victim | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w12 pilgrim | junk | pilgrim's | A | listed | - | near | kept |
| w12 pilgrim | junk | kilgore | A | listed | - | near | kept |
| w12 pilgrim | junk | ingram | B | - | listed | near | kept |
| w12 pilgrim | junk | william | B | - | listed | near | kept |
| w13 storm | perfect | warm | A+B | listed | listed | perfect | kept (agreed) |
| w13 storm | perfect | form | A+B | listed | listed | perfect | kept (agreed) |
| w13 storm | perfect | swarm | A+B | listed | listed | perfect | kept (agreed) |
| w13 storm | near/slant | born | A+B | near | near | near | kept (agreed, classes agree) |
| w13 storm | near/slant | torn | A+B | near | near | near | kept (agreed, classes agree) |
| w13 storm | near/slant | harm | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w13 storm | junk | torme | A | listed | - | perfect | kept |
| w13 storm | junk | orme | A+B | listed | listed | perfect | kept |
| w13 storm | junk | storm's | B | - | listed | near | kept |
| w14 prayer | perfect | there | A+B | listed | listed | perfect | kept (agreed) |
| w14 prayer | perfect | air | A+B | listed | listed | perfect | kept (agreed) |
| w14 prayer | perfect | care | A+B | listed | listed | perfect | kept (agreed) |
| w14 prayer | near/slant | here | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w14 prayer | near/slant | fear | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w14 prayer | near/slant | more | A | slant | - | slant | not kept: 2 agreed already, rule 2 not triggered |
| w14 prayer | near/slant | stairs | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w14 prayer | junk | claire | A+B | listed | listed | perfect | kept |
| w14 prayer | junk | o'hare | A | listed | - | perfect | kept |
| w14 prayer | junk | pierre | B | - | listed | perfect | kept |
| w15 wake | perfect | take | A+B | listed | listed | perfect | kept (agreed) |
| w15 wake | perfect | make | A+B | listed | listed | perfect | kept (agreed) |
| w15 wake | perfect | break | A+B | listed | listed | perfect | kept (agreed) |
| w15 wake | near/slant | late | A+B | near | near | near | kept (agreed, classes agree) |
| w15 wake | near/slant | wait | A | near | - | near | not chosen (see Additions) |
| w15 wake | near/slant | back | A | slant | - | slant | **added-from-A** |
| w15 wake | near/slant | woke | B | - | slant | slant | not chosen (see Additions) |
| w15 wake | near/slant | weak | B | - | slant | slant | not chosen (see Additions) |
| w15 wake | junk | jacque | A | listed | - | perfect | kept |
| w15 wake | junk | shaik | A | listed | - | perfect | kept |
| w15 wake | junk | kate | B | - | listed | near | kept |
| w15 wake | junk | lake's | B | - | listed | near | kept |
| w16 angel | near/slant | strange | A | near | - | near | not chosen (see Additions) |
| w16 angel | near/slant | change | A | near | - | near | not chosen (see Additions) |
| w16 angel | near/slant | danger | A+B | near | near | near | kept (agreed, classes agree) |
| w16 angel | near/slant | stranger | B | - | near | near | **added-from-B** |
| w16 angel | near/slant | cradle | B | - | near | near | not chosen (see Additions) |
| w16 angel | junk | ange | A | listed | - | near | kept |
| w16 angel | junk | angel's | A+B | listed | listed | near | kept |
| w16 angel | junk | rachel | B | - | listed | near | kept |
| w17 dust | perfect | trust | A+B | listed | listed | perfect | kept (agreed) |
| w17 dust | perfect | must | A+B | listed | listed | perfect | kept (agreed) |
| w17 dust | perfect | just | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w17 dust | perfect | rust | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w17 dust | near/slant | us | A+B | near | near | near | kept (agreed, classes agree) |
| w17 dust | near/slant | lost | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w17 dust | near/slant | first | A | slant | - | slant | not kept: 2 agreed already, rule 2 not triggered |
| w17 dust | near/slant | past | B | - | slant | slant | not kept: 2 agreed already, rule 2 not triggered |
| w17 dust | junk | ustrust | A | listed | - | perfect | kept |
| w17 dust | junk | yust | A | listed | - | perfect | kept |
| w17 dust | junk | 'cause | B | - | listed | near | kept |
| w17 dust | junk | proust | B | - | listed | slant | kept |
| w18 mystery | perfect | history | A+B | listed | listed | perfect | kept (agreed) |
| w18 mystery | near/slant | misty | A | near | - | near | not chosen (see Additions) |
| w18 mystery | near/slant | sister | A | near | - | near | not chosen (see Additions) |
| w18 mystery | near/slant | mastery | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w18 mystery | near/slant | misery | B | - | near | near | not chosen (see Additions) |
| w18 mystery | near/slant | victory | B | - | near | near | **added-from-B** |
| w18 mystery | junk | history's | A+B | listed | listed | near | kept |
| w18 mystery | junk | kristy | A | listed | - | near | kept |
| w18 mystery | junk | christie | B | - | listed | near | kept |
| w19 gentle | perfect | mental | A+B | listed | listed | perfect | kept (agreed) |
| w19 gentle | perfect | rental | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w19 gentle | perfect | sentimental | A+B | listed | listed | perfect | kept (agreed) |
| w19 gentle | perfect | accidental | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w19 gentle | near/slant | settle | A+B | near | near | near | kept (agreed, classes agree) |
| w19 gentle | near/slant | temple | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w19 gentle | near/slant | mantle | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w19 gentle | near/slant | tender | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w19 gentle | junk | yentl | A | listed | - | perfect | kept |
| w19 gentle | junk | sentell | A | listed | - | perfect | kept |
| w19 gentle | junk | kendall | B | - | listed | near | kept |
| w19 gentle | junk | mendel | B | - | listed | near | kept |
| w20 ghost | perfect | most | A+B | listed | listed | perfect | kept (agreed) |
| w20 ghost | perfect | coast | A+B | listed | listed | perfect | kept (agreed) |
| w20 ghost | perfect | host | A+B | listed | listed | perfect | kept (agreed) |
| w20 ghost | near/slant | close | A+B | near | near | near | kept (agreed, classes agree) |
| w20 ghost | near/slant | hope | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w20 ghost | near/slant | lost | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w20 ghost | near/slant | frost | B | - | slant | slant | not kept: 2 agreed already, rule 2 not triggered |
| w20 ghost | junk | yost | A+B | listed | listed | perfect | kept |
| w20 ghost | junk | khost | A | listed | - | perfect | kept |
| w20 ghost | junk | prost | B | - | listed | slant | kept |
| w21 warmth | near/slant | storm | A+B | near | near | near | kept (agreed, classes agree) |
| w21 warmth | near/slant | north | A+B | near | near | near | kept (agreed, classes agree) |
| w21 warmth | near/slant | warm | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w21 warmth | near/slant | form | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w21 warmth | junk | dorman | A | listed | - | near | kept |
| w21 warmth | junk | cormier | A | listed | - | near | kept |
| w21 warmth | junk | thor | B | - | listed | near | kept |
| w21 warmth | junk | orme | B | - | listed | near | kept |
| w22 hollow | perfect | follow | A+B | listed | listed | perfect | kept (agreed) |
| w22 hollow | perfect | swallow | A+B | listed | listed | perfect | kept (agreed) |
| w22 hollow | perfect | wallow | A+B | listed | listed | perfect | kept (agreed) |
| w22 hollow | near/slant | sorrow | A+B | near | near | near | kept (agreed, classes agree) |
| w22 hollow | near/slant | shallow | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w22 hollow | near/slant | yellow | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w22 hollow | junk | apollo | A+B | listed | listed | perfect | kept |
| w22 hollow | junk | gonzalo | A | listed | - | perfect | kept |
| w22 hollow | junk | rollo | B | - | listed | perfect | kept |
| w23 pray | perfect | day | A+B | listed | listed | perfect | kept (agreed) |
| w23 pray | perfect | way | A+B | listed | listed | perfect | kept (agreed) |
| w23 pray | perfect | stay | A+B | listed | listed | perfect | kept (agreed) |
| w23 pray | near/slant | praise | A | near | - | near | **added-from-A** |
| w23 pray | near/slant | place | A | near | - | near | not chosen (see Additions) |
| w23 pray | near/slant | rain | A | near | - | near | not chosen (see Additions) |
| w23 pray | near/slant | grace | B | - | near | near | **added-from-B** |
| w23 pray | near/slant | faith | B | - | near | near | not chosen (see Additions) |
| w23 pray | near/slant | name | B | - | near | near | not chosen (see Additions) |
| w23 pray | junk | 'kay | A+B | listed | listed | perfect | kept |
| w23 pray | junk | fda | A | listed | - | perfect | kept |
| w23 pray | junk | cia | B | - | listed | perfect | kept |
| w24 beautiful | near/slant | dutiful | A+B | near | near | near | kept (agreed, classes agree) |
| w24 beautiful | near/slant | true | A | near | - | near | not chosen (see Additions) |
| w24 beautiful | near/slant | you | A | near | - | near | not chosen (see Additions) |
| w24 beautiful | near/slant | useful | B | - | near | near | not chosen (see Additions) |
| w24 beautiful | near/slant | pitiful | B | - | slant | slant | **added-from-B** |
| w24 beautiful | junk | bruce | A | listed | - | near | kept |
| w24 beautiful | junk | lou | A | listed | - | near | kept |
| w24 beautiful | junk | judith | B | - | listed | near | kept |
| w24 beautiful | junk | rudolph | B | - | listed | near | kept |
| w25 glory | perfect | story | A+B | listed | listed | perfect | kept (agreed) |
| w25 glory | perfect | gory | A+B | listed | listed | perfect | kept (agreed) |
| w25 glory | perfect | allegory | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w25 glory | near/slant | more | A | near | - | near | not chosen (see Additions) |
| w25 glory | near/slant | before | A | near | - | near | not chosen (see Additions) |
| w25 glory | near/slant | sorry | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w25 glory | near/slant | forty | B | - | near | near | **added-from-B** |
| w25 glory | near/slant | fury | B | - | slant | slant | not chosen (see Additions) |
| w25 glory | junk | corey | A+B | listed | listed | perfect | kept |
| w25 glory | junk | gorey | A | listed | - | perfect | kept |
| w25 glory | junk | laurie | B | - | listed | perfect | kept |
| w26 weary | perfect | dreary | A+B | listed | listed | perfect | kept (agreed) |
| w26 weary | perfect | cheery | A+B | listed | listed | perfect | kept (agreed) |
| w26 weary | perfect | eerie | A+B | listed | listed | perfect | kept (agreed) |
| w26 weary | near/slant | near | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w26 weary | near/slant | fear | A+B | near | near | near | kept (agreed, classes agree) |
| w26 weary | near/slant | very | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w26 weary | near/slant | merry | B | - | slant | slant | not kept: 2 agreed already, rule 2 not triggered |
| w26 weary | junk | o'leary | A+B | listed | listed | perfect | kept |
| w26 weary | junk | geary | A+B | listed | listed | perfect | kept |
| w27 desert | perfect | hurt | A+B | listed | listed | perfect (first pronunciations only: none) | kept (agreed) |
| w27 desert | perfect | dirt | A+B | listed | listed | perfect (first pronunciations only: none) | kept (agreed) |
| w27 desert | perfect | alert | A+B | listed | listed | perfect (first pronunciations only: none) | kept (agreed) |
| w27 desert | near/slant | heard | A+B | near | near | near (first pronunciations only: none); **variant-dependent** | kept (agreed, classes agree) |
| w27 desert | near/slant | earth | A+B | near | near | near (first pronunciations only: none); **variant-dependent** | kept (agreed, classes agree) |
| w27 desert | near/slant | word | A | near | - | near (first pronunciations only: none) | not kept: 2 agreed already, rule 2 not triggered |
| w27 desert | near/slant | thirst | B | - | near | near (first pronunciations only: none) | not kept: 2 agreed already, rule 2 not triggered |
| w27 desert | junk | bert | A+B | listed | listed | perfect | kept |
| w27 desert | junk | kurt | A+B | listed | listed | perfect | kept |
| w28 entrance | near/slant | sentence | A+B | near | near | near | kept (agreed, classes agree) |
| w28 entrance | near/slant | presence | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w28 entrance | near/slant | repentance | A+B | near | near | near | kept (agreed, classes agree) |
| w28 entrance | near/slant | remembrance | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w28 entrance | junk | fentress | A | listed | - | near | kept |
| w28 entrance | junk | ventress | A | listed | - | near | kept |
| w28 entrance | junk | prentiss | B | - | listed | near | kept |
| w28 entrance | junk | clemens | B | - | listed | near | kept |
| w29 surrender | perfect | tender | A+B | listed | listed | perfect | kept (agreed) |
| w29 surrender | perfect | slender | A+B | listed | listed | perfect | kept (agreed) |
| w29 surrender | perfect | render | A+B | listed | listed | perfect | kept (agreed) |
| w29 surrender | near/slant | remember | A+B | near | near | near | kept (agreed, classes agree) |
| w29 surrender | near/slant | forever | A+B | near | near | near | kept (agreed, classes agree) |
| w29 surrender | near/slant | wonder | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w29 surrender | junk | zehnder | A | listed | - | perfect | kept |
| w29 surrender | junk | wender | A | listed | - | perfect | kept |
| w29 surrender | junk | brenda | B | - | listed | near | kept |
| w29 surrender | junk | zender | B | - | listed | perfect | kept |
| w30 spirit | near/slant | near | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w30 spirit | near/slant | merit | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w30 spirit | near/slant | inherit | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w30 spirit | near/slant | lyric | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w30 spirit | junk | jarrett | A | listed | - | slant | kept |
| w30 spirit | junk | irit | A | listed | - | perfect | kept |
| w30 spirit | junk | garrett | B | - | listed | slant | kept |
| w30 spirit | junk | barrett | B | - | listed | slant | kept |
| w31 flame | perfect | name | A+B | listed | listed | perfect | kept (agreed) |
| w31 flame | perfect | same | A+B | listed | listed | perfect | kept (agreed) |
| w31 flame | perfect | came | A+B | listed | listed | perfect | kept (agreed) |
| w31 flame | near/slant | rain | A+B | near | near | near | kept (agreed, classes agree) |
| w31 flame | near/slant | time | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w31 flame | near/slant | home | A | slant | - | slant | not kept: 2 agreed already, rule 2 not triggered |
| w31 flame | near/slant | dream | B | - | slant | slant | not kept: 2 agreed already, rule 2 not triggered |
| w31 flame | junk | graeme | A+B | listed | listed | perfect | kept |
| w31 flame | junk | mayme | A | listed | - | perfect | kept |
| w31 flame | junk | james | B | - | listed | near | kept |
| w32 crown | perfect | down | A+B | listed | listed | perfect | kept (agreed) |
| w32 crown | perfect | town | A+B | listed | listed | perfect | kept (agreed) |
| w32 crown | perfect | gown | A+B | listed | listed | perfect | kept (agreed) |
| w32 crown | near/slant | sound | A+B | near | near | near | kept (agreed, classes agree) |
| w32 crown | near/slant | proud | A+B | near | near | near | kept (agreed, classes agree) |
| w32 crown | near/slant | throne | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w32 crown | junk | browne | A+B | listed | listed | perfect | kept |
| w32 crown | junk | mccown | A | listed | - | perfect | kept |
| w32 crown | junk | braun | B | - | listed | slant | kept |
| w33 tune | perfect | moon | A+B | listed | listed | perfect | kept (agreed) |
| w33 tune | perfect | soon | A+B | listed | listed | perfect | kept (agreed) |
| w33 tune | perfect | noon | A+B | listed | listed | perfect | kept (agreed) |
| w33 tune | near/slant | room | A+B | near | near | near | kept (agreed, classes agree) |
| w33 tune | near/slant | true | A+B | near | near | near | kept (agreed, classes agree) |
| w33 tune | near/slant | sun | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w33 tune | junk | rangoon | A | listed | - | perfect | kept |
| w33 tune | junk | cancun | A+B | listed | listed | perfect | kept |
| w33 tune | junk | kuhn | B | - | listed | perfect | kept |
| w34 tremble | perfect | resemble | A+B | listed | listed | perfect | kept (agreed) |
| w34 tremble | perfect | assemble | A+B | listed | listed | perfect | kept (agreed) |
| w34 tremble | near/slant | temple | A+B | near | near | near | kept (agreed, classes agree) |
| w34 tremble | near/slant | humble | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w34 tremble | near/slant | gamble | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w34 tremble | junk | kemble | A+B | listed | listed | perfect | kept |
| w34 tremble | junk | pemble | A | listed | - | perfect | kept |
| w34 tremble | junk | tremblay | B | - | listed | near | kept |
| w35 mourn | perfect | born | A+B | listed | listed | perfect | kept (agreed) |
| w35 mourn | perfect | torn | A+B | listed | listed | perfect | kept (agreed) |
| w35 mourn | perfect | worn | A+B | listed | listed | perfect | kept (agreed) |
| w35 mourn | near/slant | more | A+B | near | near | near | kept (agreed, classes agree) |
| w35 mourn | near/slant | storm | A+B | near | near | near | kept (agreed, classes agree) |
| w35 mourn | near/slant | warm | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w35 mourn | junk | horne | A+B | listed | listed | perfect | kept |
| w35 mourn | junk | bjorn | A | listed | - | perfect | kept |
| w35 mourn | junk | thorne | B | - | listed | perfect | kept |
| w36 drift | perfect | gift | A+B | listed | listed | perfect | kept (agreed) |
| w36 drift | perfect | lift | A+B | listed | listed | perfect | kept (agreed) |
| w36 drift | perfect | shift | A+B | listed | listed | perfect | kept (agreed) |
| w36 drift | near/slant | mist | A+B | near | near | near | kept (agreed, classes agree) |
| w36 drift | near/slant | left | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w36 drift | near/slant | soft | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w36 drift | junk | tifft | A | listed | - | perfect | kept |
| w36 drift | junk | credithrift | A | listed | - | perfect | kept |
| w36 drift | junk | schmidt | B | - | listed | near | kept |
| w36 drift | junk | swift's | B | - | listed | near | kept |
| w37 beginning | perfect | winning | A+B | listed | listed | perfect | kept (agreed) |
| w37 beginning | perfect | spinning | A+B | listed | listed | perfect | kept (agreed) |
| w37 beginning | perfect | sinning | A | listed | - | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w37 beginning | perfect | grinning | B | - | listed | perfect | not kept: 2 agreed already, rule 2 not triggered |
| w37 beginning | near/slant | living | A+B | near | near | near | kept (agreed, classes agree) |
| w37 beginning | near/slant | singing | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w37 beginning | near/slant | running | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w37 beginning | near/slant | burning | B | - | slant | slant | not kept: 2 agreed already, rule 2 not triggered |
| w37 beginning | junk | flynn | A | listed | - | near | kept |
| w37 beginning | junk | quinn | A | listed | - | near | kept |
| w37 beginning | junk | henning | B | - | listed | slant | kept |
| w37 beginning | junk | benning | B | - | listed | slant | kept |
| w38 danger | perfect | stranger | A+B | listed | listed | perfect | kept (agreed) |
| w38 danger | perfect | ranger | A+B | listed | listed | perfect | kept (agreed) |
| w38 danger | perfect | manger | A+B | listed | listed | perfect | kept (agreed) |
| w38 danger | near/slant | strange | A | near | - | near | not chosen (see Additions) |
| w38 danger | near/slant | change | A | near | - | near | not chosen (see Additions) |
| w38 danger | near/slant | angel | A+B | near | near | near | kept (agreed, classes agree) |
| w38 danger | near/slant | ginger | B | - | slant | slant | not chosen (see Additions) |
| w38 danger | near/slant | avenger | B | - | slant | slant | **added-from-B** |
| w38 danger | junk | aungier | A | listed | - | perfect | kept |
| w38 danger | junk | pranger | A | listed | - | perfect | kept |
| w38 danger | junk | grainger | B | - | listed | near | kept |
| w38 danger | junk | stranger's | B | - | listed | near | kept |
| w39 lullaby | perfect | sky | A+B | listed | listed | perfect | kept (agreed) |
| w39 lullaby | perfect | cry | A+B | listed | listed | perfect | kept (agreed) |
| w39 lullaby | perfect | goodbye | A+B | listed | listed | perfect | kept (agreed) |
| w39 lullaby | near/slant | night | A+B | near | near | near | kept (agreed, classes agree) |
| w39 lullaby | near/slant | light | A | near | - | near | not kept: 2 agreed already, rule 2 not triggered |
| w39 lullaby | near/slant | time | A+B | near | near | near | kept (agreed, classes agree) |
| w39 lullaby | near/slant | eyes | B | - | near | near | not kept: 2 agreed already, rule 2 not triggered |
| w39 lullaby | junk | dui | A | listed | - | perfect | kept |
| w39 lullaby | junk | bligh | A | listed | - | perfect | kept |
| w39 lullaby | junk | mumbai | B | - | listed | perfect | kept |
| w39 lullaby | junk | mri | B | - | listed | perfect | kept |
| w40 minute | near/slant | limit | A+B | near | near | near | kept (agreed, classes agree) |
| w40 minute | near/slant | finish | A+B | near | near | near | kept (agreed, classes agree) |
| w40 minute | near/slant | planet | A+B | slant | slant | slant | kept (agreed, classes agree) |
| w40 minute | junk | sinnott | A | listed | - | perfect | kept |
| w40 minute | junk | minute's | A+B | listed | listed | near | kept |
| w40 minute | junk | bennett | B | - | listed | slant | kept |
