# Rhyme panel check 2: blind labeller B log (2026-12-03)

Output: [label-B.tsv](label-B.tsv). There are 40 queries. 33 of them have a perfect list, 93 words in all. 7 are marked `-`: *pilgrim, angel, warmth, beautiful, entrance, spirit, minute*. There are 120 near or slant words (74 near, 46 slant) and 80 junk items. Labeller B is a Claude agent. These labels aren't committed.

## What I opened
- `research/21-pronunciation-probe.md`, the **Definitions** section. My read of it also took in the bars table, the run rules and the top of Results, through "More numbers". All of that is research/21's own run.
- `research/24-rhyme-panel-check.md`:
  - "What the 8 fixes change", with the 2026-12-03 amendment;
  - "The test set (blind)", "The bars", "Rules for the run" and the first "Known limits";
  - the second "Known limits" block, under Results, lines 280–291.

  A `grep -i 'walk\|holden'` also showed research/24's result lines about the old queries *walk* and *golden*. Neither word is in this set.
- `research/probes/rhyme-panel2/queries.tsv`: the 40 words.
- `/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.dict`, SHA-256 `81917843c7f44ce2b094ac63873c2c7a4cf802040792c455ba3ca406891c3d22`. I opened it only through `grep` and my own awk checker (below), for the 40 query words and the words I had already picked. I never searched it for rhymes.
- `/usr/share/dict/words`, which links to `web2`. I used `grep -x`, case-sensitive, to check that no junk item is a lower-case entry.
- `git status --short` on the worktree. It lists the files that exist. I didn't open any of them.

## What I did not open
- No Swift source under `marginalia-rhyme/app` or `/Users/home/Claude/marginalia/app`. I ran no Marginalia binary.
- No frequency table: nothing in `marginalia-build/data/wordfreq`, and no `tools/build-wordfreq.swift`.
- No `run-panel.tsv` and no panel output of any kind.
- None of `rhyme-panel2/expected*.tsv`, `label-A.tsv` or `label-A-log.md`. Labeller A's two files showed up in a directory listing partway through my work. I didn't open them.
- `rhyme-panel2/overlap-log.md`. It wasn't on my list, and it could describe how the query set was chosen.
- Nothing a reconciler wrote, and not research/24's old `probes/rhyme-panel/expected.tsv`.
- No other part of research/24's Results.
- No Python, no downloads, no builds. Nothing was committed.

## How I chose
1. **Words first, from my own knowledge.** For each query I wrote down the rhymes an ordinary writer would reach for first. I then checked each one against CMUdict.
2. **Class check.** A short awk script in the scratchpad (copied below) applies the definitions to every pair of pronunciations and keeps the closest class:
   - research/21's tail, perfect and near;
   - research/24 fix 1: slant needs a non-empty part after the vowel;
   - research/24 fix 2, as amended: identical means phone-for-phone the same, with the main stress (1) on the same vowels.

   It reproduces the documented examples: *tree / go* none, *billow / below* none, *insight / incite* not identical, *cereal / serial* identical, *walk / rock* perfect through *walk(2)*, *love / move* slant, *time / mine* near. All 213 listed words (93 perfect, 120 near or slant) came back in the class I labelled, with 0 mismatches.
3. **Picks I dropped or moved after the check** (research/24's lesson from *walk(2)*):
   - *hollow*: *tomorrow*, *borrow* and *willow* end in OW2, so their research/21 tail is just OW, and the class is **none**. I used *sorrow* (near), *shallow* and *yellow* (slant) instead.
   - *glory / starry*: *starry* ends in IY2, so the class is none. I dropped it.
   - *weary / query*: *query* is K W IY1 R IY0, so it's slant, not perfect. I dropped it.
   - *mourn / morn*: phone-for-phone the same with the same stress, so **identical**. I left it out of perfect.
   - *beautiful / dutiful*: CMUdict has D UW1 T IY0 F AH0 L, so it's **near**, not perfect. I list it as near. *beautiful* has no common perfect rhyme in CMUdict, so it's `-`.
   - *minute / sonnet*: *sonnet* is IH0, so the class is none. I used *planet* (slant) instead.
   - Pairs I checked and found to be none: *storm / firm*, *mourn / turn*, *beginning / ending*, *danger / anger*, *beautiful / wonderful*. None of them is listed.
   - *hurricane / again* is perfect through *again(2)* AH0 G EY1 N, so it isn't near or slant. I didn't use it.
   - *desert / dessert* is identical through *desert(2)*. I didn't list it.
4. **Words with two senses.** These are judgement calls, flagged for the reconciler:
   - *wound*: both senses are everyday words, so I list one rhyme set for each. *found* and *ground* rhyme through *wound(1)* W AW1 N D, the past tense of *wind*. *tuned* rhymes through *wound(2)* W UW1 N D, the injury.
   - *desert*: the noun DEZ-ert has no common perfect rhyme. The verb or *dessert* sound, *desert(2)* D IH0 Z ER1 T, gives *hurt, dirt, alert*. Writers use *desert / hurt* a lot, so I listed them. The near words *earth, thirst, heard* also come through *desert(2)*.
   - *minute*: written down without context, the word nearly always means the unit of time, MIN-it. That sense has no common one-word perfect rhyme, so I put `-`. The tiny sense, *minute(2)* M AY0 N UW1 T, makes *cute, acute, suit* perfect under the pooled rule. I left them out. research/24's next-attempt item 4 counts lists filled by a pooled second sense as a defect.
5. **Weak matches (panel-only rule, for information).** *butterfly, hurricane, paradise* and *lullaby* end on a secondary-stressed vowel with a main stress before it. Every perfect word I list for them is perfect only through the research/21 tail:
   - *fly, sky, high*;
   - *rain, pain, train*;
   - *ice, twice, price*;
   - *goodbye, sky, cry*.

   Under research/24's "main stress first" amendment, the panel marks these **weak** and sorts them after every other entry in the perfect group. Their near and slant words also match only through the research/21 tail. I kept them, because they're exactly what a writer expects for these words. Their classes are right under the definitions. Whether weak matches still make the top 15 is for the panel to show.
6. **Common near and slant.** For each query I picked up to 3 everyday words a writer would plausibly use as an off-rhyme. I preferred a mix of near and slant where a common slant exists. Slant isn't possible for *butterfly, pray, lullaby* and *hurricane* (rain sense): their tail has nothing after the vowel, and fix 1 needs something there. So those get near words only.
7. **Junk.** Each item is a name, a place, an abbreviation, a leading-apostrophe clitic or a possessive. Each one:
   - is **in CMUdict**, so it could really show up;
   - lands in a real group for its query: 40 perfect, 32 near and 8 slant, all checked with the awk script;
   - is **not** a lower-case entry in `/usr/share/dict/words`, checked with `grep -x` on all 80.

   By type: 12 possessives, 3 clitics (*'round, 'cause, 'kay*), 3 abbreviations (*fbi, cia, mri*), and 62 person or place names.
   - **Dropped because web2 has them in lower case:** *elaine, dorm, blair, blake, jake, faust, corp, york, mae, rory, burt, clift, taft, granger, tate, rufus, tory, lori, ame, kraft*. This is the *holden* lesson from research/24.
   - **Dropped because CMUdict doesn't have them:** *tomb's, leather's, feather's, munder, blunder's, thunder's, swarm's, norm's, dre, yusuf, beauty's, mystery's, lyft, danger's*.
   - **Dropped because their class is none:** *milgram* (AE2), *rangel, engel, lucille, fyi*.

## Known limits of this list
- "Common" and "obvious" are one Claude agent's judgement of everyday English. They aren't measured.
- *angel* and *entrance* get `-` for perfect. I couldn't think of a common one-word perfect rhyme for either.
- *lady* and *mystery* have one perfect word each (*shady*, *history*). *glory* and *tremble* have two each.
- *beautiful*'s junk (*judith, rudolph*) only shares the UW vowel. It's near, but it sits in a far near tier, so it's a weaker test than the others.
- *blum* (B L UW1 M) is a phone-for-phone homophone of *bloom*, so it would be name-junk in the **identical** group. I used *hume* and *room's* instead. It's noted here in case the reconciler wants a check on that group.

## The checker (awk, scratchpad only, reads only cmudict.dict)
```awk
# usage: awk -f classify.awk pairs.txt cmudict.dict   (pairs.txt: "query candidate" per line)
function strip(s){ gsub(/[0-9]/,"",s); return s }
function tailstart(n, a,   i){ for(i=n;i>=1;i--) if(a[i] ~ /[12]$/) return i; for(i=n;i>=1;i--) if(a[i] ~ /[0-9]$/) return i; return 0 }
function mainstart(n, a,   i,t){ t=tailstart(n,a); if(t>0 && a[t] ~ /2$/){ for(i=t-1;i>=1;i--) if(a[i] ~ /1$/) return i } return t }
function tailfrom(n,a,s,   i,r){ r=""; for(i=s;i<=n;i++) r = r (i>s?" ":"") strip(a[i]); return r }
function ident(p,q,   n,m,a,b,i){ n=split(p,a," "); m=split(q,b," "); if(n!=m) return 0; for(i=1;i<=n;i++){ if(strip(a[i])!=strip(b[i])) return 0; if((a[i] ~ /1$/) != (b[i] ~ /1$/)) return 0 } return 1 }
function cls(p,q,usemain,   n,m,a,b,s,t,ta,tb,va,vb,ra,rb){
  if(!usemain && ident(p,q)) return 4
  n=split(p,a," "); m=split(q,b," ")
  s = usemain ? mainstart(n,a) : tailstart(n,a); t = usemain ? mainstart(m,b) : tailstart(m,b)
  if(s==0||t==0) return 0
  ta=tailfrom(n,a,s); tb=tailfrom(m,b,t)
  va=strip(a[s]); vb=strip(b[t])
  ra=tailfrom(n,a,s+1); rb=tailfrom(m,b,t+1); if(s+1>n) ra=""; if(t+1>m) rb=""
  if(ta==tb) return 3
  if(va==vb) return 2
  if(ra==rb && ra!="") return 1
  return 0
}
BEGIN{ name[4]="identical"; name[3]="perfect"; name[2]="near"; name[1]="slant"; name[0]="none" }
NR==FNR { if(NF>=2){ np++; pq[np]=$1; pc[np]=$2; need[$1]=1; need[$2]=1 } ; next }
{ w=$1; sub(/\(.*\)$/,"",w); if(!(w in need)) next; line=$0; sub(/ *#.*$/,"",line); sub(/^[^ ]+ /,"",line); cnt[w]++; pr[w,cnt[w]]=line }
END{
  for(k=1;k<=np;k++){ q=pq[k]; c=pc[k]
    if(!(q in cnt)){ print q"\t"c"\tUNKNOWN-QUERY"; continue }
    if(!(c in cnt)){ print q"\t"c"\tUNKNOWN"; continue }
    best=-1; bestm=-1; how=""
    for(i=1;i<=cnt[q];i++) for(j=1;j<=cnt[c];j++){
      x = (q==c) ? 4 : cls(pr[q,i],pr[c,j],0); if(x>best){best=x; how=i"/"j}
      y = (q==c) ? 4 : cls(pr[q,i],pr[c,j],1); if(y>bestm) bestm=y }
    weak = (best==3 && bestm<3) ? "WEAK" : ""; weak = weak " main=" name[bestm]
    pc_s=""; for(j=1;j<=cnt[c];j++) pc_s = pc_s (j>1?" | ":"") pr[c,j]
    printf "%s\t%s\t%s\t%s\tvia %s\t[%s]\n", q, c, name[best], weak, how, pc_s }
}
```
The class is the research/21 class, taking the closest over every pair of pronunciations. `main=` is a rough model of research/24's panel-only "main stress first" rule. It applies that rule to both words, so it's information only and doesn't change any label.
