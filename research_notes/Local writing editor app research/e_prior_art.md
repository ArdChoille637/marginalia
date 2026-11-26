# Prior Art & Competitive Landscape: Non-Composing, Fully Local macOS Span-Flagging Editor

(Researched 2026-11-26. Sources are public, unclassified web pages. Many 2026 pricing and review figures come from secondary or aggregator sites and are marked as such.)

## Feature/approach comparison of existing tools (ProWritingAid, Hemingway/Plus, Grammarly, LanguageTool, iA Writer, Scrivener, Ulysses, Novelcrafter, Sudowrite, Plottr/Campfire, local-LLM Mac tools)

### Takeaway
The market splits three ways, and none of the groups offers the whole target product. (1) Flag-and-coach checkers (ProWritingAid, Hemingway, Grammarly, LanguageTool) now ship cloud generative rewriters as well. (2) Calm, AI-free manuscript editors (Scrivener, Ulysses, iA Writer) flag little or nothing. iA Writer's Style Check is closest in spirit: it is local and never rewrites, but it uses fixed lists and offers no replacement options. (3) Generative fiction suites (Sudowrite, Novelcrafter) compose text. A batch of small 2025–26 Mac utilities (Tidy, Write Lint, Brisktype, WunderType, Stanza) run local models, but they rewrite whole selections as system-wide "fix my text" shortcuts. They are not manuscript editors and do not limit changes to a span.

### Cited Findings
**Hemingway Editor / Hemingway Editor Plus**
- Plus "leverages cloud-based AI" for rewrites. Each sentence or paragraph rewrite costs one credit per sentence, and grammar fixes are unlimited — [Hemingway: Rewriting text with AI tools](https://hemingwayapp.com/help/docs/rewriting-text-with-ai-tools)
- The rewriter offers "eight styles" (for example more confident, formal, or friendly) — [Hemingway sentence rewriter](https://hemingwayapp.com/sentence-rewriter)
- A Reedsy review says the AI features run on OpenAI technology. Not confirmed on the official site, and the review is undated — [Reedsy Hemingway review](https://reedsy.com/blog/hemingway-app-review)
- In Aug 2026 Hemingway stopped flagging all adverbs. It now flags only intensifiers and adverbs paired with weak verbs, and the broader flagging can be turned back on. This is a vendor response to over-flagging — [Hemingway blog, 2026-08-18](https://4.hemingwayapp.com/blog/posts/20260818-improving-how-hemingway-detects-weakeners)
- Classic (legacy, desktop) and Plus (AI) are different products. One aggregator lists Classic desktop at about $19.99 one-time. No verified current Plus price found — [saascompared (aggregator)](https://saascompared.pages.dev/blog/grammarly-vs-prowritingaid-vs-hemingway/)

**ProWritingAid**
- Offers 20+ reports, a Style Report with selectable categories, and Custom Style Guides — [PWA help: Writing Style Report](https://help.prowritingaid.com/article/31-what-does-the-writing-style-report-do)
- Generative features "Sparks" and "Rephrase" can be turned off in settings — [PWA help: turn off Sparks](https://help.prowritingaid.com/article/255-how-can-i-turn-off-sparks-windows); [PWA Responsible AI](https://prowritingaid.com/responsible-ai)
- PWA's own guidance acknowledges passive-voice flags are advisory and can be ignored when the passive is deliberate — [PWA help](https://prowritingaid.com/art/905/prowritingaid:-a-cure-for-overwriting.aspx)

**Grammarly (now under Superhuman)**
- Its generative AI (GrammarlyGO, 2023) learns a user's style and rewrites text in it — [TechCrunch 2023](https://techcrunch.com/2023/10/25/grammarlys-new-generative-ai-feature-learns-your-style-and-applies-it-to-any-text)
- "Voice" features build a profile from the user's writing and apply it to rewrites (Business/Enterprise plans) — [Grammarly support: voice features](https://support.grammarly.com/hc/en-us/articles/23153676821773-Introducing-voice-features)
- "Expert Review" (launched August 2025) attributed AI-generated feedback to real living and dead writers without their consent. It was disabled on 11 March 2026 after backlash. A class action by journalist Julia Angwin against Superhuman is pending — [Engadget](https://engadget.com/ai/grammarly-has-disabled-its-tool-offering-generative-ai-feedback-credited-to-real-writers-201614257.html); [AppleInsider 2026-03-12](https://appleinsider.com/articles/26/03/12/grammarly-wisely-killed-off-feature-that-plagiarized-top-writers-voices)
- Grammarly has said it researches on-device writing assistance. This is engineering research, not a guarantee that its product runs fully on device — [Grammarly engineering blog](https://www.grammarly.com/blog/engineering/efficient-on-device-writing-assistance/)

**LanguageTool**
- The open-source core can be self-hosted (for example `brew install languagetool`), and browser extensions can point at a local server. Premium is not available locally except as an Enterprise on-premise version — [LT forum](https://forum.languagetool.org/t/self-hosted-and-macos-mail-slack-and-safari/9842)
- The native Mac app cannot be pointed at your own server (for example for Mail). The ticket has no timeline. Safari also blocks HTTPS pages from calling an HTTP localhost server, so an HTTPS proxy is needed — [LT forum](https://forum.languagetool.org/t/self-hosted-and-macos-mail-slack-and-safari/9842)

**iA Writer**
- Style Check flags fillers, redundancies, and clichés by striking through words. "No deletions occur unless you choose to do them." Text "stays private and on your device," and Custom Patterns support regex. It offers no replacement wording — [iA Style Check (Mac)](https://ia.net/writer/support/editor/style-check?tab=mac); [Introducing Style Check](https://ia.net/topics/introducing-style-check)
- Style Check on Windows is described as having "no AI" — [iA Style Check Windows](https://ia.net/writer/support/editor/style-check/style-check-windows)
- "Authorship" marks AI-inserted text (dimmed) versus human edits. Apple Intelligence changes are dimmed automatically, a "Paste as AI" option exists, and detection runs locally — [iA Authorship](https://ia.net/writer/support/editor/authorship); [Wikipedia: iA Writer](https://en.wikipedia.org/wiki/IA_Writer); [iA: staying in control of Apple's AI writing tools](https://ia.net/topics/how-to-stay-in-control-of-apples-ai-writing-tools)

**Scrivener / Ulysses**
- "Scrivener itself contains no artificial intelligence (AI), nor does it participate in any data scraping activity" — [L&L KB](https://scrivener.tenderapp.com/help/kb/general/does-scrivener-use-ai)
- On macOS 15.1+, Apple Intelligence prompts appear inside Scrivener, and L&L says the app has no way to exclude them — [L&L blog](https://www.literatureandlatte.com/blog/scrivener-and-ai-why-do-i-see-ai-prompts-in-my-scrivener-projects-on-mac)
- L&L forum staff report at least as many users who want no AI anywhere near their projects as users who request AI — [L&L forum](https://forum.literatureandlatte.com/t/adding-ai-tools-to-scrivener/133222?page=3)
- Ulysses is described as having no AI integration. This is a secondary source; no official 2025 statement was found — [Monster Romance Reviews software guide](https://monsterromancereviews.substack.com/p/digital-quills-a-software-guide-for); [inkl/TechRadar](https://www.inkl.com/news/i-m-a-writer-who-won-t-use-generative-ai-here-are-7-ai-free-tools-that-actually-support-real-writing)

**Novelcrafter / Sudowrite (generative fiction suites)**
- Novelcrafter's Codex is a wiki-style story bible that links entries to the manuscript. The app is BYOK across many models and officially supports local models via LM Studio and Ollama, on the same device or the LAN — [Novelcrafter LM Studio docs](https://www.novelcrafter.com/help/docs/ai-connections/lm-studio); [Does Novelcrafter provide its own AI](https://www.novelcrafter.com/help/faq/ai-connections/does-novelcrafter-provide-its-own-ai); [Tom's Guide 2026](https://www.tomsguide.com/ai/writing-a-novel-in-2026-heres-why-chatgpt-alone-wont-get-you-to-the-finish-line)
- Sudowrite's Story Bible and Story Engine draft prose. A reviewer reports the Story Bible makes recurring errors that must be caught by hand — [Reedsy Sudowrite guide](https://reedsy.com/blog/guide/book-writing-software/sudowrite/)
- Sudowrite faced an authors' backlash in 2023 over training data and Story Engine. The co-founder reports death threats against him; the company says its training data was consent-based — [Distractify](https://www.distractify.com/p/sudowrite-controversy); [Jason Sanford, Genre Grapevine](https://jasonsanford.substack.com/p/genre-grapevine-on-the-sudowrite)

**Plottr / Campfire** — see the story-notes section below.

**Local-LLM writing tools on macOS (2025–26)**
- Tidy: fixes grammar in any app using the on-device Apple Intelligence model — [Product Hunt](https://www.producthunt.com/p/tidy-6/tidy-8)
- Write Lint: a menu-bar app using Apple's on-device Foundation Models, with optional cloud via the user's own Claude/OpenAI key — [Product Hunt](https://www.producthunt.com/products/write-lint/makers)
- Brisktype: a system-wide on-Mac model, $39 one-time — [Product Hunt](https://www.producthunt.com/products/brisktype)
- WunderType: local via Ollama or OpenAI — [Product Hunt](https://www.producthunt.com/p/wundertype/wundertype)
- Stanza: local model, BYOK, or Stanza Cloud — [Product Hunt](https://www.producthunt.com/products/stanza-app)
- WitNote: "Local AI Writer" on the App Store — [App Store](https://apps.apple.com/app/id6756833873)
- Grammit: a local-only LLM grammar checker built as a Chrome extension on Chrome's Prompt API (Gemma 3n) — [Show HN](https://hn.svelte.dev/item/45053553)
- A MacRumors thread asks for an AI word processor for Mac that uses only open-source local models, which suggests the demand is not fully met — [MacRumors forum](https://forums.macrumors.com/threads/ai-word-processor-for-mac-that-uses-only-open-source-local-ai-models.2469523)

### Inferences
- iA Writer is the nearest philosophical neighbour: local, never rewrites, authorship-aware. But Style Check uses fixed lists and regex only, with no semantic flags and no "choose a replacement" options. A target app that adds local-LLM span-level alternatives on top of an iA-style "you decide" interaction would fill a clear slot.
- The local Mac utilities prove that on-device models (Apple Foundation Models, Ollama/MLX) are viable in 2026. They work on whole selections in arbitrary apps and are grammar/polish-oriented. None appears to be a long-form manuscript editor that keeps the edit scope to the flagged span.
- Novelcrafter-with-Ollama is the only long-form tool found that can run fully local, but it is built to compose.

### Gaps
- No primary source confirmed whether any of these Product Hunt utilities restrict output to a span, as opposed to rewriting the whole selection. Their descriptions suggest whole-selection rewriting.
- Ulysses' 2025–26 AI stance was not confirmed from its own site.
- No current verified Hemingway Plus price was found.
- No hands-on check was made of Apple Intelligence Writing Tools' "Proofread" mode (on-device/Private Cloud Compute). It is a relevant system-level competitor but was not researched here.

## Privacy / data handling and offline capability

### Takeaway
Among the checkers, the major vendors promise "no training on your text," but processing still happens in the cloud. Only iA Writer (Style Check, Authorship), self-hosted LanguageTool (free tier, browser extension route), Scrivener/Ulysses (no AI), and the small local-model utilities keep text on the device. No-training promises are not the same as offline processing.

### Cited Findings
- **Hemingway Plus:** the vendor says customer content is not used to train AI and that data is encrypted in transit and at rest. It has no SOC 2/ISO certification yet, and rewrites use cloud AI — [Hemingway Security](https://4.hemingwayapp.com/security); [Hemingway AI docs](https://hemingwayapp.com/help/docs/rewriting-text-with-ai-tools)
- **ProWritingAid:** "We don't feed your text into the AI that generates the Sparks suggestions, and we don't use your text to train any of our algorithms" — [PWA Sparks](https://prowritingaid.com/features/AI-Sparks); [PWA help: training](https://help.prowritingaid.com/article/254-would-you-use-my-writing-to-train-sparks)
- ProWritingAid's offline status conflicts between sources. Its own material says the desktop app needs an internet connection; FileHorse claims partial offline use. The official statement is more credible — [PWA desktop](https://prowritingaid.com/en/App/Desktop); [FileHorse](https://www.filehorse.com/download-prowritingaid-desktop/)
- **ProWritingAid:** a secondary privacy comparison (Nov 2026) says analysed text is deleted after processing unless saved in the Web Editor. It also notes that no-training policies are not equivalent to offline processing — [positioniseverything](https://www.positioniseverything.net/privacy-first-grammarly-alternatives-desktop-and-mobile-picks/)
- **Grammarly:** a "Product Improvement and Training" control decides whether user content (including GrammarlyGO content) trains its models. Users must turn it off in account settings. On team accounts it is on by default and an admin can disable it — [Grammarly support](https://support.grammarly.com/hc/en-us/articles/25555503115277); [Grammarly Trust](https://www.grammarly.com/trust); [Superhuman help](https://help.superhuman.com/hc/en-us/articles/46242180015501-Product-Improvement-and-Training-Control)
- **Grammarly (2023):** a controversy arose over GrammarlyGO training on user content, with the opt-out at the time reportedly limited to business customers — [Michael Tsai blog, 2023](https://mjtsai.com/blog/2023/08/14/grammarlygo-training-on-user-content-with-questionable-opt-out/)
- **LanguageTool:** local only via the self-hosted open-source server. Premium is cloud-only except for Enterprise on-premise, and the Mac app cannot use a custom server — [LT forum](https://forum.languagetool.org/t/self-hosted-and-macos-mail-slack-and-safari/9842)
- **iA Writer:** Style Check text "stays private and on your device." Authorship detection is local — [iA Style Check](https://ia.net/writer/support/editor/style-check?tab=mac); [iA Authorship](https://ia.net/writer/support/editor/authorship)
- **Scrivener:** no AI and no data scraping. However, macOS Apple Intelligence prompts intrude and cannot be disabled per app — [L&L KB](https://scrivener.tenderapp.com/help/kb/general/does-scrivener-use-ai); [L&L blog](https://www.literatureandlatte.com/blog/scrivener-and-ai-why-do-i-see-ai-prompts-in-my-scrivener-projects-on-mac)
- **Novelcrafter:** can be kept local only if the user wires up LM Studio or Ollama; otherwise text goes to the chosen cloud provider (BYOK) — [Novelcrafter LM Studio](https://www.novelcrafter.com/help/docs/ai-connections/lm-studio)
- **Plottr:** AI is "Off By Default" and requires a confirmation click before it runs — [Plottr: Off By Default](https://plottr.com/ai-in-plottr-workflow/)

### Inferences
- "Fully local + semantic (LLM-grade) flags + no composition" is not offered by any incumbent. Privacy-strict writers today must choose between rule-based local tools (iA, self-hosted LT) and cloud AI that comes with promises.
- Apple's system-level Writing Tools inject generative rewrite affordances even into AI-free apps such as Scrivener. A no-compose app may want to opt its text views out of Writing Tools, or mark their output, as iA Authorship does. This is a differentiator and also a design requirement.

### Gaps
- Sudowrite's and Campfire's current privacy and training terms were not fetched.
- No independent audit of any vendor's "no training" claims was found.

## Writer complaints (tone, over-flagging, ghostwriting/voice, homogenization, privacy, cost)

### Takeaway
The complaints are consistent. Rule-based checkers over-flag and impose a one-size style that does not fit fiction or distinctive voices. Generative features cross from correcting into rewriting, which communities and platforms treat as "AI writing." Peer-reviewed and preprint research finds that LLM suggestions homogenize style and content. Privacy and training fears, plus Grammarly's 2026 "Expert Review" scandal, erode trust. Subscription prices rose in 2026.

### Cited Findings
- **Over-flagging / poor fit for fiction:** Reedsy gives Hemingway 2/5, calling its rigid approach a poor fit for fiction writers or anyone with a distinctive literary voice — [Reedsy](https://reedsy.com/blog/hemingway-app-review)
- **Over-flagging:** a Hemingway critic says it treats every long sentence as a problem. Hemingway labels passages "very hard to read" — [Lulu review](https://blog.lulu.com/hemingway-editor-review/); [Medium walkthrough](https://medium.com/write-a-catalyst/edit-like-a-beast-a-walkthrough-of-hemingway-editor-51be714607da)
- **Over-flagging:** Hemingway itself reduced adverb flagging in Aug 2026, which implicitly concedes over-flagging — [Hemingway blog](https://4.hemingwayapp.com/blog/posts/20260818-improving-how-hemingway-detects-weakeners)
- **Over-flagging:** Ben Blatt's data shows that even adverb critics like Stephen King use adverbs at rates similar to other authors, which undercuts blanket adverb rules — [Simon & Schuster, *Nabokov's Favorite Word Is Mauve*](https://www.simonandschuster.com/books/Nabokovs-Favorite-Word-Is-Mauve/Ben-Blatt/9781501105395); [NPR](https://www.npr.org/sections/theprotojournalist/2014/03/05/282887992/hemingway-doesnt-always-live-up-to-his-code)
- **Over-flagging / alert fatigue:** a ProWritingAid Capterra reviewer says passive-voice flags are unnecessary, especially for academic writing — [Capterra PWA reviews](https://www.capterra.com/p/170745/ProWritingAid/reviews/?page=3)
- **Over-flagging / alert fatigue:** a Nira review says PWA "may have too much information" and that less experienced writers may treat every suggestion as mandatory — [Nira](https://nira.com/prowritingaid-review/)
- **Ghostwriting / "rewrites my voice":** Choice of Games permits but discourages AI grammar checkers because they "fix" grammar automatically or "just rewrite (or even write) large chunks of text for you" — [CoG forum](https://forum.choiceofgames.com/t/what-is-the-verdict-on-editing-apps/166332); [CoG: We Don't Use AI](https://www.choiceofgames.com/make-your-own-games/we-dont-use-ai/)
- **Ghostwriting:** Royal Road's AI-text policy says basic Grammarly spell, comma, and clarity fixes won't trigger its detector, but Grammarly AI may make extensive edits that read as AI-generated — [Royal Road blog](https://www.royalroad.com/blog/57)
- **Ghostwriting:** itch.io jam guidance says Grammarly "should only be correcting your writing and not writing it for you" — [itch.io](https://itch.io/jam/nerdyteachers-game-design-jam-1/topic/4732031/is-grammarly-allow)
- **Ghostwriting:** on Mythic Scribes, writers draw the line at composition — "I don't use it for the actual composition" — [Mythic Scribes](https://mythicscribes.com/community/goto/post?id=384754)
- **Ghostwriting:** Goodreads author groups debate whether agents treat Grammarly as "use of AI" — [Goodreads](https://www.goodreads.com/topic/show/23094116-query-is-grammarly-considered-use-of-ai-by-agents?tab=book)
- **Ghostwriting / AI-detection risk:** Originality.ai found that using Hemingway's AI fixes may raise a text's AI-detection score, a concrete harm for authors — [Originality.ai](https://originality.ai/blog/hemingway-editor-plus-readability-review)
- **Homogenization:** co-writing with InstructGPT increased similarity between authors and reduced lexical and content diversity; base GPT-3 had no significant effect — [Padmakumar & He, arXiv 2309.05196](https://arxiv.org/pdf/2309.05196)
- **Homogenization:** AI suggestions led Indian participants to adopt Western writing styles (CHI '25, n=118) — [Agarwal, Naaman, Vashistha, arXiv 2409.11360](https://arxiv.org/pdf/2409.11360)
- **Homogenization:** variance in writing complexity declined after LLMs were introduced, across datasets — [arXiv 2502.11266](https://arxiv.org/pdf/2502.11266)
- **Homogenization:** humans diverge from AI suggestions over time and recover much, but not all, of the lost diversity. Participants more experienced with AI relied on it more and produced more homogeneous stories (2026 preprint) — [arXiv 2604.03529](https://arxiv.org/html/2604.03529v1)
- **Privacy / ethics / training:** Grammarly's Expert Review used real writers' names without consent and was disabled in March 2026. A class action is pending, and the CEO defended the concept while admitting it "didn't work very well" — [Engadget](https://engadget.com/ai/grammarly-has-disabled-its-tool-offering-generative-ai-feedback-credited-to-real-writers-201614257.html); [Nieman Lab](https://www.niemanlab.org/tag/ai-writing/)
- **Privacy / training:** the GrammarlyGO training opt-out controversy of 2023 — [mjtsai.com](https://mjtsai.com/blog/2023/08/14/grammarlygo-training-on-user-content-with-questionable-opt-out/)
- **Privacy / training:** the Sudowrite backlash over training data — [Distractify](https://www.distractify.com/p/sudowrite-controversy)
- **Privacy / training:** a Scrivener forum reports strong user demand for keeping AI out of projects — [L&L forum](https://forum.literatureandlatte.com/t/adding-ai-tools-to-scrivener/133222?page=3)
- **Subscription cost:** ProWritingAid Premium reportedly rose from $79 to $120/yr in 2026, with a new Premium Pro tier at $144/yr and lifetime at $399. These figures come from aggregators and were not verified on the official page — [Capterra pricing](https://www.capterra.com/p/170745/ProWritingAid/pricing); [Techpresso](https://academy.techpresso.co/reviews/is-prowritingaid-worth-it)
- **Subscription cost:** Grammarly Premium is about $144/yr or $30/mo, with no lifetime option (aggregator) — [saascompared](https://saascompared.pages.dev/blog/grammarly-vs-prowritingaid-vs-hemingway/)
- **Subscription cost:** Brisktype, a local alternative, sells for $39 one-time — [Product Hunt](https://www.producthunt.com/products/brisktype)

### Inferences
- The "correct vs. compose" boundary that communities and platforms (Royal Road, CoG, itch.io, agents) enforce maps directly onto a span-only, non-composing design. Such a tool could plausibly be marketed as "never crosses the line," which a generic rewriter cannot claim.
- Span-only replacement options, chosen by the writer, plausibly reduce homogenization relative to whole-passage rewrites, because the writer keeps authorship of everything outside the span. This is an inference; the cited studies tested full suggestions or co-writing, not span-limited choices.
- The over-flagging complaints argue for few flags that can each be turned off, with honest severity, instead of percentage scores and "hard to read" labels.

### Gaps
- Direct Reddit (r/writing, r/fantasywriters) and Hacker News threads were not surfaced by search. The complaint evidence comes from reviews, Capterra, the CoG, Mythic Scribes, Goodreads, and L&L forums, and platform policies. r/fantasywriters' AI rule text was not retrieved.
- No source found used the specific word "patronizing" for Hemingway or Grammarly. The tone complaints are paraphrases ("rigid," "very hard to read" labels, treating suggestions as mandatory).

## Automatic story notes / character sheets from manuscript text, and argument mapping for essays

### Takeaway
Auto-extraction of characters from a manuscript exists only in cloud generative suites (Sudowrite's smart import into Character cards; Novelcrafter's Codex auto-links mentions; Story Snap-style "book bible" generators). Plottr and Campfire remain mostly manual: Campfire imports DOCX/EPUB into chapters, and Plottr's AI is opt-in brainstorming. Argument mapping tools (Argdown, Kialo, Rationale) are standalone and manual, and none extracts an argument map from a draft essay locally.

### Cited Findings
- **Sudowrite:** "smart import" can instantly create Character cards from existing text. Users have requested semi-automatic character extraction — [Sudowrite docs: Characters](https://docs.sudowrite.com/using-sudowrite/1ow1qkGqof9rtcyGnrWUBS/characters/a7tdE1ZB8KvAwMD3Mopwpd); [Sudowrite feedback](https://feedback.sudowrite.com/p/semi-automatic-character-extractjion); [Story Bible changelog Jun 2024](https://feedback.sudowrite.com/changelog/even-more-new-features-for-story-bible)
- **Novelcrafter:** the Codex tracks characters, locations, objects, and lore and automatically links entries to the manuscript text — [Tom's Guide](https://www.tomsguide.com/ai/writing-a-novel-in-2026-heres-why-chatgpt-alone-wont-get-you-to-the-finish-line)
- **Plottr:** planned AI features (Mar 2024, updated Dec 2024) include random idea generation, filling a character sheet with random ideas, and summarizing your book. These do not extract characters from a manuscript, and AI is off by default — [Plottr's AI future](https://plottr.com/plottrs-ai-future/); [Off By Default](https://plottr.com/ai-in-plottr-workflow/)
- **Story Snap** (discussed by a Plottr-associated founder on a podcast) turns an uploaded manuscript into a "book bible" with character profiles via AI models in under five minutes. Its relationship to Plottr is unconfirmed — [PublishDrive podcast](https://publishdrive.com/brave-new-bookshelf-36-story-bibles-story-snap-cameron-sutter-plottr.html)
- **Campfire:** a character builder with 100+ manual attributes, and DOCX/EPUB import that splits into chapters. No AI extraction is documented — [Campfire Character Builder](https://www.campfirewriting.com/character-builder); [Campfire word processor](https://campfirewriting.com/word-processor)
- **Argdown:** an open-source, text-first (Markdown-like) syntax for argument maps, with VS Code and Pandoc integration and an Obsidian plugin — [GitHub argdown](https://github.com/argdown/argdown); [Obsidian Argdown plugin](https://community.obsidian.md/plugins/obsidian-argdown-plugin)
- **Kialo:** an online structured-debate platform using argument trees. Kialo Edu offers private classroom debates — [Wikipedia: Kialo](https://en.wikipedia.org/wiki/Kialo)
- **Kialo:** a critic says Kialo makes it hard to see which arguments matter — [EA Forum](https://forum-bots.effectivealtruism.org/posts/HmYfoKW6FuyFHmwcJ/why-is-argument-mapping-not-more-common-in-ea-rationality)
- **Rationale:** a visual, paid argument-mapping tool. The sources are low-quality listicles — [Gitnux listicle](https://gitnux.org/best/argument-mapping-software/); [Wikipedia: Argument map](https://www.wikipedia.org/wiki/Argument_map)

### Inferences
- A local, read-only "story notes" pass would be differentiated if it extracts characters, places, and timeline mentions from the manuscript into sheets with citations back to source spans, and never generates lore. Existing extractors are cloud-based and sit inside composing suites (Sudowrite) or require BYOK setup (Novelcrafter).
- An essay mode that drafts an Argdown-style claim/support map from the writer's own sentences, as an index of spans and not new prose, appears to have no direct competitor. Argdown's plain-text format would be a natural interop/export target.

### Gaps
- Campfire's current (2026) AI features and privacy terms were not verified.
- Story Snap's ownership and data handling were not confirmed.
- No tool was found that auto-extracts an argument map from essay prose. Absence in search results is weak evidence, not proof.

---
**THE GAP (summary for report writer):** No 2026 product combines all of the following: (a) a native macOS long-form editor, (b) 100% on-device analysis with no cloud fallback, (c) semantic, LLM-grade flagging limited to marked spans, with few, quiet flags that can each be toggled, (d) replacement options limited strictly to the flagged span and chosen by the writer, never auto-applied and never composing new sentences or passages, and (e) optional read-only extraction of story notes or argument structure that cites source spans. The closest pieces are spread across products: iA Writer (local, non-rewriting, authorship marking, but list-based and offering no options), self-hosted LanguageTool (local, but rule-based, with free-tier limits and Mac app limits), Novelcrafter + Ollama (local-capable, but composing), and Tidy/Write Lint/Brisktype (local models, but whole-selection system-wide rewriters). Demand signals include community "correct ≠ compose" norms, the Scrivener forum's no-AI cohort, homogenization research, the Grammarly Expert Review backlash, and 2026 subscription price rises.
