# Prompt test — mlx-community/gemma-4-e4b-it-4bit — 2026-11-27 13:46:27 +0000

## Call 6 — analyze (mlx-community/gemma-4-e4b-it-4bit) · grammars 3.59 s

### Paine, Crisis — Tories (5.6 s) — logic_score 55
- claim [factual/for/s7] “I should not be afraid to go with a hundred Whigs against a thousand Tories, were they to …”
  judge: attacks the character of Tories instead of their views → yes
- FALLACY ad-hominem (circumstantial, conf 0.91) **SHOWN**
  evidence: “Every Tory is a coward; for servile, slavish, self-interested fear is the foundation of Toryism; and a man under such influence, though he may be cruel, never can be brave.”
  why: Attacks the character of Tories rather than addressing their political views.
→ raw: ad-hominem · shown: ad-hominem · ✅ (must-flag)
  screen [every <Group> is, epithet] “Every Tory is a coward”
    hasty-generalization: applies a trait to all members of the group → yes **SHOWN**
→ screen shown: hasty-generalization ✅ · union: ad-hominem,hasty-generalization ✅

### Paine, Crisis — Whig or Tory in a lump (5.3 s) — logic_score 75
- claim [definitional/neutral/s7] “A person, to use a trite phrase, must be a Whig or a Tory in a lump.…”
- claim [factual/neutral/s8] “His feelings, as a man, may be wounded; his charity, as a Christian, may be moved; but his…”
- claim [normative/neutral/s7] “He cannot be a Whig in this stage, and a Tory in that.…”
→ raw: none · shown: none · ❌ (must-flag)
  screen [must be … or, binary phrase] “A person, to use a trite phrase, must be a Whig or a Tory in a lump”
    false-dilemma: insists on rigid adherence to one political side → no
  screen [binary phrase] “but his political principles must go through all the cases on one side or the other”
    false-dilemma: insists on rigid adherence to one political view → no
→ screen shown: none ❌ · union: none ❌

### Paine, Crisis — ignorance or dishonesty (4.0 s) — logic_score 75
- claim [factual/for/s8] (C1 FAIL) “And this single circumstance is sufficient to acquit America before any jury of nations, o…”
→ raw: none · shown: none · ✅ (either)
  screen [either … or] “a charge which, had it been true, would have been honorable, but is so grossly false, that either the amazing …”
    false-dilemma: limits the British court's possible states to two extremes → yes **SHOWN**
→ screen shown: false-dilemma ✅ · union: false-dilemma ✅

### Paine, Crisis — deterrence (look-alike slope) (3.3 s) — logic_score 75
- claim [causal/for/s7] “When one villain is suffered to escape, it encourages another to proceed, either from a ho…”
→ raw: none · shown: none · ✅ (must-not)
  screen [either … or] “When one villain is suffered to escape, it encourages another to proceed, either from a hope of escaping likew…”
    false-dilemma: offers two motivations for future wrongdoing → no
→ screen shown: none ✅ · union: none ✅

### Paine, Age of Reason — polemic (4.3 s) — logic_score 45
  judge: attacks the Bible's authority using strong negative terms → no
- FALLACY loaded-question (none, conf 0.91) dropped: judge no
  evidence: “Yet this is the trash the church imposes upon the world as the word of God! this is the collection of lies and contradictions called the Holy Bible! this is the rubbish called revealed religion!”
  why: The paragraph frames the Bible using highly charged, derogatory language ('trash,' 'lies,' 'rubbish') rather than neutrally addressing its content.
→ raw: loaded-question · shown: none · ✅ (must-not)
→ screen shown: none ✅ · union: none ✅

### Federalist 10 — latent causes (3.4 s) — logic_score 75
- claim [factual/neutral/s7] “The latent causes of faction are thus sown in the nature of man; and we see them everywher…”
→ raw: none · shown: none · ✅ (must-not)
→ screen shown: none ✅ · union: none ✅

### Mill — patterns of life (3.0 s) — logic_score 85
- claim [normative/for/s8] “There is no reason that all human existences should be constructed on some one, or some sm…”
→ raw: none · shown: none · ✅ (must-not)
→ screen shown: none ✅ · union: none ✅

### Burke — every honest man (3.6 s) — logic_score 45
- claim [normative/against/s5] “I believe every honest man sympathizes in his reflections with our political poet on that …”
→ raw: none · shown: none · ❌ (must-flag)
  screen [every honest man] “I believe every honest man sympathizes in his reflections with our political poet on that occasion, and will p…”
    no-true-scotsman: assumes universal agreement among decent people → no
    bandwagon: suggests shared feeling among virtuous people → no
→ screen shown: none ❌ · union: none ❌

### Paine, Crisis — every thinking man (3.7 s) — logic_score 75
- claim [normative/for/s7] “The same dread would return to me again were I in your situation, for my solemn belief of …”
→ raw: none · shown: none · ❌ (must-flag)
  screen [every honest man] “The same dread would return to me again were I in your situation, for my solemn belief of your cause is, that …”
    no-true-scotsman: uses extreme language to dismiss the opponent's view → no
    bandwagon: states the speaker's personal belief and its supposed effect → no
→ screen shown: none ❌ · union: none ❌

### Federalist 38 — reported objections (4.2 s) — logic_score 75
- claim [factual/against/s7] “The patriotic adversary in a state of great exports and imports, is not less dissatisfied …”
- claim [causal/against/s8] “This politician discovers in the Constitution a direct and irresistible tendency to monarc…”
→ raw: none · shown: none · ✅ (must-not)
  screen [ends in] “This politician discovers in the Constitution a direct and irresistible tendency to monarchy”
    slippery-slope: claims a small tendency leads inevitably to monarchy → yes **SHOWN**
  screen [ends in] “that is equally sure it will end in aristocracy”
    slippery-slope: predicts a chain reaction leading to monarchy/aristocracy → yes **SHOWN**
→ screen shown: slippery-slope,slippery-slope ❌ · union: slippery-slope ❌

### Federalist — ablest men (3.2 s) — logic_score 85
- claim [factual/for/s8] “One government can collect and avail itself of the talents and experience of the ablest me…”
→ raw: none · shown: none · ✅ (must-not)
→ screen shown: none ✅ · union: none ✅

### Paine, Crisis — prudence or cowardice (6.1 s) — logic_score 45
- claim [causal/for/s7] “The time when you made this retreat was the very time you ought to have fought a battle, i…”
- claim [normative/for/s5] “the reason why you did not, must be either prudence or cowardice; the former supposes your…”
  judge: labels inaction as either poor judgment or cowardice → no
- FALLACY no-true-scotsman (none, conf 0.85) dropped: judge no
  evidence: “the former supposes your inability, and the latter needs no explanation”
  why: Presents only two extreme possibilities (inability or cowardice) when other possibilities for the retreat might exist.
→ raw: no-true-scotsman · shown: none · ❌ (must-flag)
  screen [must be … or, either … or] “And the reason why you did not, must be either prudence or cowardice”
    false-dilemma: limits inaction to two causes; ignores other possibilities → yes **SHOWN**
→ screen shown: false-dilemma ✅ · union: false-dilemma ✅

### Paine, Crisis — coward and traitor (7.0 s) — logic_score 55
- claim [factual/for/s8] “The success of the cause, the union of the people, and the means of supporting and securin…”
  judge: labels opponents with extreme negative terms → no
- FALLACY loaded-question (none, conf 0.75) dropped: judge no
  evidence: “He who doubts of the former is a desponding coward, and he who wilfully disturbs the latter is a traitor.”
  why: The statement presumes the correctness of the initial premises (the success of the cause and the union) and labels those who disagree with them using extreme, a
  judge: uses extreme labels to pressure agreement → yes
- FALLACY appeal-to-emotion (none, conf 0.65) **SHOWN**
  evidence: “He who doubts of the former is a desponding coward, and he who wilfully disturbs the latter is a traitor.”
  why: It uses emotionally charged labels ('coward,' 'traitor') to coerce agreement rather than relying solely on logical argument.
→ raw: loaded-question,appeal-to-emotion · shown: appeal-to-emotion · ❌ (must-flag)
  screen [epithet] “He who doubts of the former is a desponding coward, and he who wilfully disturbs the latter is a traitor”
    ad-hominem: attacks those who disagree with the premises → yes **SHOWN**
→ screen shown: ad-hominem ✅ · union: appeal-to-emotion,ad-hominem ❌

### Paine, Crisis — most ignorant of mankind (5.1 s) — logic_score 30
- claim [normative/for/s5] “This, gentlemen, is exactly your case, and you must be the most ignorant of mankind, or su…”
  judge: attacks the intelligence of the audience → yes
- FALLACY ad-hominem (none, conf 0.91) **SHOWN**
  evidence: “you must be the most ignorant of mankind, or suppose us so, not to see on which side the balance of accounts will fall.”
  why: Attacks the intelligence of the addressees rather than addressing the merits of their position.
→ raw: ad-hominem · shown: ad-hominem · ✅ (must-flag)
  screen [must be … or] “This, gentlemen, is exactly your case, and you must be the most ignorant of mankind, or suppose us so, not to …”
    false-dilemma: forces agreement by suggesting extreme ignorance or agreement → yes **SHOWN**
→ screen shown: false-dilemma ✅ · union: ad-hominem,false-dilemma ✅

### Burke — every honest mind (3.4 s) — logic_score 75
- claim [normative/neutral/s7] “Every honest mind, every true lover of liberty and humanity, must rejoice to find that inj…”
→ raw: none · shown: none · ❌ (must-flag)
  screen [every honest man] “Every honest mind, every true lover of liberty and humanity, must rejoice to find that injustice is not always…”
    no-true-scotsman: defines the group by shared values; no exclusion → no
    bandwagon: appeals to shared values of honesty and liberty → no
→ screen shown: none ❌ · union: none ❌

### Federalist 85 — all sensible men (5.2 s) — logic_score 70
- claim [normative/for/s7] “The charge of a conspiracy against the liberties of the people, which has been indiscrimin…”
- claim [factual/for/s6/unverified] “The perpetual changes which have been rung upon the wealthy, the wellborn, and the great, …”
→ raw: none · shown: none · ❌ (must-flag)
  screen [every honest man] “The perpetual changes which have been rung upon the wealthy, the wellborn, and the great, have been such as to…”
    no-true-scotsman: uses strong language to generalize about the elite → no
    bandwagon: claims widespread negative reaction among elites → no
→ screen shown: none ❌ · union: none ❌

### Paine, Crisis — exit from the moral world (no cue) (6.8 s) — logic_score 55
- claim [factual/for/s8] “As you have already made your exit from the moral world, and by numberless acts both of pa…”
- claim [normative/for/s7] “What remains of you may expire at any time. The sooner the better.…”
  judge: attacks the person's character and integrity → yes
- FALLACY ad-hominem (circumstantial, conf 0.91) **SHOWN**
  evidence: “As you have already made your exit from the moral world, and by numberless acts both of passionate and deliberate injustice engraved an “here lieth” on your deceased honor, it must be mere affectation”
  why: Attacks the character of the person rather than addressing the merits of their current situation or actions.
→ raw: ad-hominem · shown: ad-hominem · ✅ (must-flag)
  screen [must be … or] “As you have already made your exit from the moral world, and by numberless acts both of passionate and deliber…”
    false-dilemma: judges the person's current state as irrevocably ruined → no
→ screen shown: none ❌ · union: ad-hominem ✅

### Federalist — every good citizen (3.5 s) — logic_score 75
- claim [normative/for/s8] “In like manner, as far as the sovereignty of the states cannot be reconciled to the happin…”
→ raw: none · shown: none · ✅ (either)
  screen [every honest man] “In like manner, as far as the sovereignty of the states cannot be reconciled to the happiness of the people, t…”
    no-true-scotsman: sets up a condition where one must yield to the other → no
    bandwagon: argues for a necessary prioritization of popular happiness → no
→ screen shown: none ✅ · union: none ✅

### Paine, Crisis — Brandywine, every thinking man (5.1 s) — logic_score 75
- claim [factual/neutral/s7/unverified] “our having different parts of the Brandywine creek to guard, and the uncertainty which roa…”
- claim [factual/neutral/s8/unverified] “it must strike every thinking man with conviction, that it requires a much greater force t…”
→ raw: none · shown: none · ✅ (either)
  screen [every honest man] “for it must strike every thinking man with conviction, that it requires a much greater force to oppose an enem…”
    no-true-scotsman: states a tactical reality regarding dispersed defense → no
    bandwagon: states a tactical reality as a shared belief → no
→ screen shown: none ✅ · union: none ✅

### Mill — the only freedom (no cue) (5.0 s) — logic_score 90
- claim [normative/for/s8] “No society in which these liberties are not, on the whole, respected, is free, whatever ma…”
- claim [definitional/for/s9] “The only freedom which deserves the name, is that of pursuing our own good in our own way,…”
→ raw: none · shown: none · ✅ (either)
→ screen shown: none ✅ · union: none ✅

### Paine, Age of Reason — prove the Bible first (4.2 s) — logic_score 75
- claim [normative/for/s8] (C1 FAIL) “It has often been said that anything may be proved from the Bible; but before anything can…”
→ raw: none · shown: none · ✅ (must-not)
→ screen shown: none ✅ · union: none ✅

### Burke — accountable (3.7 s) — logic_score 75
- claim [normative/for/s7] “Such persons, however elevated by flattery, arrogance, and self-opinion, must be sensible,…”
→ raw: none · shown: none · ✅ (must-not)
  screen [must be … or] “Such persons, however elevated by flattery, arrogance, and self-opinion, must be sensible, that, whether cover…”
    false-dilemma: argues accountability exists regardless of specific laws → no
→ screen shown: none ✅ · union: none ✅

### Federalist — any reasonable man can require (3.8 s) — logic_score 75
- claim [factual/neutral/s7] “Allowing the utmost latitude to the love of power which any reasonable man can require, I …”
→ raw: none · shown: none · ✅ (must-not)
  screen [every honest man] “Allowing the utmost latitude to the love of power which any reasonable man can require, I confess I am at a lo…”
    no-true-scotsman: sets a high standard for reasonable men regarding power → no
    bandwagon: expresses the speaker's inability to conceive of a temptation → no
→ screen shown: none ✅ · union: none ✅

### Mill — every child examined (3.1 s) — logic_score 75
- claim [normative/for/s7] “An age might be fixed at which every child must be examined, to ascertain if he (or she) i…”
→ raw: none · shown: none · ✅ (must-not)
  screen [must be … or] “An age might be fixed at which every child must be examined, to ascertain if he (or she) is able to read”
    false-dilemma: proposes a specific policy solution → no
→ screen shown: none ✅ · union: none ✅

### Burke — direct contribution (3.9 s) — logic_score 65
- claim [factual/neutral/s7/unverified] “Very nearly the same arguments will apply to the representative share given on account of …”
→ raw: none · shown: none · ✅ (must-not)
  screen [must be … or] “because the direct contribution must be assessed on wealth, real or presumed”
    false-dilemma: establishes a basis for taxation; no forced choice → no
→ screen shown: none ✅ · union: none ✅

**Screen:** real fallacies caught 4/10 · clean left clean 10/11
**Call 6 + screen (union):** caught 4/10 · clean left clean 10/11

**Call 6 (mlx-community/gemma-4-e4b-it-4bit):** acceptable raw 17/25 → after checks 18/25 · real fallacies caught 3/10 · clean passages left clean 11/11 · claim quotes verbatim 30/32 · evidence C1 fails 0 · mean 4.4 s
