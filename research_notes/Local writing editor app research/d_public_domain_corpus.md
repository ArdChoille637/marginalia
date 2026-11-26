# Bundled public-domain example corpus for pattern-exemplar retrieval (offline, macOS)

Research date: 2026-11-26. Not legal advice. gutenberg.org returned HTTP 503 for every page fetch during this session, so the Project Gutenberg (PG) license wording below comes from search-result extracts of the official pages, not a full read. Re-read the live license before shipping.

## Legal: US PD cutoff, PG license/trademark, Standard Ebooks, Wikisource, HathiTrust, non-US terms

### Takeaway
Confirmed: works published in 1930 or earlier are in the US public domain as of Jan 1 2026, and 1931 works join them on Jan 1 2027. If the app strips every Project Gutenberg reference, it can redistribute PG texts without the PG license or a royalty. Standard Ebooks content is CC0, which makes it the cleanest source. International distribution is the main open risk: many pre-1931 works are still copyrighted in life+70 countries when the author died after roughly 1955.

### Cited Findings
- **US 2026 cutoff confirmed.** Works from 1930 entered the US public domain on Jan 1 2026, along with sound recordings from 1925. Examples include Faulkner's *As I Lay Dying*, early Nancy Drew, and Hughes's *Not Without Laughter*. Most works enter the PD 95 years after publication. — [Duke CSPD, Public Domain Day 2026](https://web.law.duke.edu/cspd/publicdomainday/2026/); [Internet Archive blog](https://blog.archive.org/2026/01/01/welcome-to-the-public-domain-in-2026/)
- **Cornell chart, updated Jan 1 2026:**
  - US works published "before 1931" are in the PD.
  - 1931–1963: in the PD if published without notice, or with notice but not renewed. Otherwise the term is 95 years.
  - 1964–1977: 95 years.
  - After 1977: generally life+70.
  - Unpublished works by authors who died before 1956 are in the PD.

  — [Cornell copyright term chart](https://guides.library.cornell.edu/copyright/publicdomain)
- **Foreign works in the US.** Foreign works published before 1931 are in the US PD. Foreign works from 1931–1977 had US copyright restored under URAA unless they were already PD in the source country on Jan 1 1996. The chart warns that foreign works published after 1928 are "likely" still in copyright in the US because of this restoration. — [Cornell chart](https://guides.library.cornell.edu/copyright/publicdomain)
- **Renewal caveat.** Duke notes that works published 1930–1977 may already be PD for lack of notice or renewal, but proving it requires research. — [Duke CSPD](https://web.law.duke.edu/cspd/publicdomainday/2026/)
- **PG license, stripping references.** Per search extracts of the official license, removing the PG license and all references to Project Gutenberg leaves a text unrestricted by US intellectual property law. The license makes its distribution conditions apply "Unless you have removed all references to Project Gutenberg." — [PG License](https://www.gutenberg.org/policy/license) (live fetch failed with 503; wording from a search extract)
- **PG permissions page.** No permission is needed for non-commercial redistribution, "with or without the 'Project Gutenberg' trademark." Royalties are required for commercial use of the trademark. Users outside the US must check whether a work is free to redistribute where they are. — [PG Permissions](https://gutenberg.org/policy/permission.html) (via search extract)
- **PG trademark conditions.** A Hugging Face dataset card summarizes the PG trademark conditions as verbatim copies only, royalties if you charge, and refunds for defective copies. — [HF manu/project_gutenberg card](https://huggingface.co/datasets/manu/project_gutenberg)
- **Reuse norms.** Wikipedia says there is no legal impediment to reselling PD works once PG references are removed. Some PG contributors have questioned commercial reuse on ethical grounds. — [Wikipedia: Project Gutenberg](https://www.wikipedia.org/wiki/Gutenberg.org)
- **Verification burden.** A Debian packaging thread notes that a maintainer must verify that "all references to Project Gutenberg are removed." — [debian-devel 2025-03](https://lists.debian.org/debian-devel/2025/03/msg00229.html)
- **Standard Ebooks.** "Content produced by or for Standard Ebooks L3C is dedicated to the public domain via the CC0 1.0 Universal Public Domain Dedication." Third-party content displayed on the site may still be under copyright. — [standardebooks.org/about](https://standardebooks.org/about); [bulk-downloads page](https://standardebooks.org/bulk-downloads)
- **HathiTrust access rules.** Works published in the US more than 95 years ago, or outside the US more than 125 years ago, are treated as PD worldwide (rights code `pd`). Non-US works between those two cutoffs are `pdus`: open to US IP addresses only. Older HathiTrust pages give conflicting cutoffs (1898, 140 years). — [UC HathiTrust help](https://help.hathitrust.universityofcalifornia.edu/support/solutions/articles/9000207726); [HathiTrust datasets](https://hathitrust.org/datasets)
- **HathiTrust research datasets.** The dataset offered to researchers outside the US contains only volumes that are PD worldwide. — [HathiTrust datasets](https://hathitrust.org/datasets)
- **Canada.** Canada moved from life+50 to life+70 effective Dec 30 2022. The change is not retroactive: works already in the PD stay there. Authors who died in 1972 or later get life+70. — [U Waterloo](https://uwaterloo.ca/copyright-at-waterloo/news/copyright-term-changes-life-plus-70-years); [CARL FAQ](https://www.carl-abrc.ca/influencing-policy/copyright/faq-term-extension-for-authored-works/)
- **Jurisdiction scope.** The Duke site covers US law only and states that terms in other countries differ. — [Duke CSPD](https://web.law.duke.edu/cspd/publicdomainday/2026/)

### Inferences
- **Safe filter for a worldwide App Store build.** Use two conditions together:
  1. Published 1930 or earlier, which clears the US.
  2. Author died 1955 or earlier, which clears life+70 jurisdictions such as the EU, UK, and Australia as of Jan 1 2026. Canada is clear for authors who died before 1972 under the old rule.

  Examples that fail the second condition: Faulkner (d. 1962), Hughes (d. 1967), Christie (d. 1976), Woolf (d. 1941, so fine), Fitzgerald (d. 1940, fine). Faulkner's 1930 novel is PD in the US but not in the EU. A simpler option is to restrict the bundled corpus to pre-1900 publications or authors who died before 1956. This applies HathiTrust-style conservatism to App Store territories.
- **Alternative: region-gated corpus packs.** The app could ship a US-only pack and a worldwide pack. This adds complexity, and App Store builds are not reliably geo-scoped by user location.
- **PG compliance.** Strip the PG header and footer (the `*** START OF ... ***` / `*** END OF ... ***` delimiters plus any "Produced by"/transcriber credit lines that mention PG). Do not use the "Project Gutenberg" name in app marketing. Attribution can name the original author, title, and year, which the trademark does not touch. Saying "Source text from Project Gutenberg" in an acknowledgment is arguably a trademark use. The conservative choice is to omit it, or to treat the app as non-commercial. If the app is sold, avoid the trademark entirely.
- **Standard Ebooks as the primary source.** CC0 covers its markup, typography modernization, and corrections, so there is no license wrinkle. Its catalog is curated literary classics and fits a "skilled author" exemplar corpus. Its spelling modernization also reduces archaic-orthography noise.
- **Wikisource.** Contributions are typically CC BY-SA and the site hosts US-PD works. Transcribed PD text itself is not copyrightable, but the policy was not verified (see Gaps).
- **HathiTrust.** Mostly OCR page scans. Low cleaning value compared with PG or Standard Ebooks. Mainly useful as a rights-determination reference.

### Gaps
- Full current text of the PG license and permissions pages: the site returned 503 throughout this session. The exact royalty terms (historically 20% of gross profits for trademark use) are not verified here.
- Wikisource copyright/licensing policy: the help page URL returned 404. Not verified.
- Whether App Store distribution counts as "commercial use" under PG trademark terms, for a free or paid app, if only stripped texts are used. Legally the stripped text is unrestricted. The trademark question only arises if PG is named.
- The 1930 publication alone does not settle EU status. The rule of the shorter term (EU Term Directive art. 7) and UK nuances were not researched here.
- Australia's and the UK's exact terms were not fetched. Life+70 there is my background knowledge, not sourced in this session.

## Practical sourcing: bulk download, cleaning, size

### Takeaway
Build from Standard Ebooks plus a PG rsync mirror (or a Hugging Face snapshot), not by scraping gutenberg.org. A curated subset of several hundred to about 2,000 works is a few hundred MB of raw text. Only a fraction of that needs to ship as passages.

### Cited Findings
- **PG robot policy.** The website is "intended for human users only," and automated access can get an IP blocked. The robot page points to wget harvesting with rate limits and to the mirroring guide for full copies. — [PG robot access policy](https://gutenberg.org/policy/robot_access.html)
- **PG mirroring.** The how-to recommends rsync and includes a generated-content module (`gutenberg-epub`). The XML/RDF catalog is in the root of the generated content "if you would like to make your own search software." — [PG Mirroring How-To](https://gutenberg.org/help/mirroring.html)
- **PG catalog feeds.** The collection updates at least monthly. A JSON OPDS2 feed is in testing, and XML OPDS feeds are expected to sunset in 2027. — [PG offline catalogs](https://www.gutenberg.org/ebooks/offline_catalogs)
- **HF `manu/project_gutenberg`.** 75,570 rows, 14.4 GB, 11 languages, about 61.3k English. PG headers and footers are NOT stripped and are delimited by `*** Start of ***` / `*** End of ***`. — [HF manu/project_gutenberg](https://huggingface.co/datasets/manu/project_gutenberg)
- **HF `deepmind/pg19`.**
  - 28,752 books published before 1919, about 11.7 GB download, Apache-2.0.
  - PG boilerplate license text removed.
  - Offensive discriminatory words mapped to placeholder tokens.

  — [HF deepmind/pg19](https://huggingface.co/datasets/deepmind/pg19)
- **Standard Ebooks bulk downloads.** Zips by subject, collection, author, and month, in various ebook formats. They are a Patrons Circle membership benefit. Individual ebooks remain free to download. — [Standard Ebooks bulk downloads](https://standardebooks.org/bulk-downloads)

### Inferences
- **Average book size.** PG19 averages about 400 KB of text per book (11.7 GB / 28.7k). A curated 1,000-book fiction subset plus about 300 essays/rhetoric/oratory volumes is roughly 0.5 GB raw text. Shipping only passages selected for exemplar quality (say 200k–500k passages of 1–5 sentences) would be about 50–150 MB of text.
- **PG19's word-masking is a mixed fit.** It addresses offensive content, but placeholder tokens are unsuitable for display. Prefer fresh PG text with your own filtering, or Standard Ebooks.
- **Cleaning pipeline:**
  1. Strip the PG header/footer and "Produced by" lines.
  2. Drop front/back matter: TOC, transcriber notes, footnote markers, illustration tags.
  3. Normalize underscores (`_italic_`) and line-wrapped text into paragraphs.
  4. Detect and drop verse, tables, and dialogue-only fragments as needed.
  5. Segment into sentences and paragraphs.
  6. Run language ID to keep English.

  Standard Ebooks XHTML is semantically marked up, which makes the cleanup much easier.
- **Essay mode sources:** Montaigne (Cotton/Florio translations), Bacon, Hazlitt, Lamb, Emerson, Thoreau, Johnson's *Rambler*, Addison/Steele, Lincoln and Douglass speeches, Burke, Paine, Federalist Papers, Orwell (d. 1950, so worldwide-clear for pre-1931 works only), and Chesterton (d. 1936). Speeches by US federal officials are PD regardless of date.

### Gaps
- Current Standard Ebooks catalog size: not stated on the fetched pages.
- Exact current PG rsync module names and total mirror size: the mirroring page could not be fetched in full.

## Retrieval: embeddings, BM25, hybrid, stylistic tagging, Swift vector indexes, budgets

### Takeaway
Use a hybrid design inside SQLite: FTS5 BM25 for lexical matches, a small English embedding model (bge-small/MiniLM class, 384-dim) for semantic matches, and precomputed stylistic-feature columns for SQL filtering. The precomputed corpus is small enough that brute-force or quantized vector search is fast on Apple Silicon. Approximate-nearest-neighbor (ANN) libraries are optional.

### Cited Findings
- **SQLite FTS5 features:**
  - `bm25()` takes per-column weights. k1=1.2 and b=0.75 are fixed. Lower scores are better.
  - Tokenizers: `unicode61`, `porter` (English stemming), and `trigram`.
  - External-content and contentless (`content=''`) tables save space. `contentless_delete=1` is available since SQLite 3.43.
  - `snippet()` and `highlight()` are built in.

  — [SQLite FTS5 docs](https://www.sqlite.org/fts5.html)
- **sqlite-vec.**
  - "A vector search SQLite extension that runs anywhere," including mobile and WASM.
  - `vec0` virtual tables with `float[N]` columns. KNN via `MATCH ... ORDER BY distance LIMIT n`.
  - MIT/Apache-2. Version v0.1.10-alpha.4, docs a work in progress.

  — [sqlite-vec docs](https://alexgarcia.xyz/sqlite-vec/)
- **sqlite-vec performance claims.** A competitor (vectorlite) calls sqlite-vec brute-force only and claims to be 3–100x faster at lower recall. A server benchmark lists sqlite-vec at 26.8 ms p50 per query. Neither is an on-device measurement. — [vectorlite](https://github.com/1yefuwang1/vectorlite); [lodedb](https://pypi.org/project/lodedb)
- **Swift wrappers for sqlite-vec.** `SQLiteVecKit` bundles sqlite-vec with a single Swift API for vector, BM25, and hybrid search, targeting iOS 17 / macOS 14. `SQLiteVec` (Get-Pally) provides Swift bindings. — [SQLiteVecKit (SPI)](https://swiftpackageindex.com/carlosypunto/SQLiteVecKit); [Get-Pally/SQLiteVec](https://github.com/Get-Pally/SQLiteVec)
- **USearch.**
  - Apache-2.0, with Swift bindings and iOS support.
  - Storage types include bf16, i8, u1 (binary), and f16.
  - Supports Apple GPUs via Metal and "NVMe views" for immutable index parts. The current README describes a "proximity graph" index.
  - Performance figures are self-reported server numbers.

  — [unum-cloud/usearch](https://github.com/unum-cloud/usearch)
- **MLX embeddings in Swift.** `MLXEmbedders` moved from mlx-swift-examples into the `mlx-swift-lm` repository. — [mlx-swift-examples releases](https://github.com/ml-explore/mlx-swift-examples/releases); [mlx-swift-lm index](https://docsearch.algolia.com/mcp/docs/repo/ml-explore/mlx-swift-lm)
- **`mzbac/mlx.embeddings`.** Swift on MLX Swift, supporting BERT (e.g., bge-micro), RoBERTa, XLM-R, and Qwen3 embedding models. Requires macOS 14+ and Swift 6. — [mzbac/mlx.embeddings](https://github.com/mzbac/mlx.embeddings)
- **`swift-embeddings`.** Runs BERT-family models with MLTensor rather than MLX. — [Get-Pally/swift-embeddings](https://github.com/Get-Pally/swift-embeddings)
- **Python/MLX tooling for offline corpus encoding.** `mlx-embedding-models` (bge-small registry entry, any BERT/RoBERTa model) and Blaizzy `mlx-embeddings`. A reported bug: some bge models were silently mean-pooled instead of CLS. After the fix, cosine similarity against the SentenceTransformers reference reached 1.0. — [taylorai/mlx_embedding_models](https://github.com/taylorai/mlx_embedding_models); [Blaizzy/mlx-embeddings](https://upd.dev/Blaizzy/mlx-embeddings)
- **Other bge-small conversions.** An MLX bge-small-en checkpoint and a third-party Core conversion of bge-small-en-v1.5 exist. — [Jaward/mlx-bge-small-en](https://huggingface.co/Jaward/mlx-bge-small-en); [kevinqz/BGE-Small-EN-v1.5-CoreAI](https://huggingface.co/kevinqz/BGE-Small-EN-v1.5-CoreAI)
- **Apple `NLContextualEmbedding`.** The doc page body could not be fetched. From the model's general knowledge (unverified):
  - macOS 14+/iOS 17+.
  - Per-token vectors, so sentence vectors require your own mean pooling.
  - Assets downloaded on demand via `requestAssets`, which needs network on first use.
  - Not positioned as a retrieval model.

  — [Apple docs (title only retrieved)](https://developer.apple.com/documentation/naturallanguage/nlcontextualembedding)

### Inferences
- **Architecture.** Precompute corpus embeddings offline at build time with Python MLX or sentence-transformers. At runtime, embed only the user's query passage, using the same model and pooling in Swift via MLXEmbedders, swift-embeddings, or a Core ML conversion. Verify that runtime and build-time vectors match (cosine ≈ 1.0) given the pooling bug above.
- **Model choice.** A 384-dim small English model (bge-small-en-v1.5 or all-MiniLM-L6-v2 class, roughly 33M params, about 65–130 MB weights at fp16/fp32) is a good fit. nomic-embed-text v1.5 (768-dim, Matryoshka-truncatable) is a stronger option at higher cost. I did not fetch the MTEB leaderboard in this session, so rankings are not verified.
- **Semantic similarity is not style similarity.** Generic embeddings capture topic more than form, and a "find a passage with the same pattern handled well" query needs the pattern. Plan to:
  - Rank primarily by structured stylistic features precomputed per passage: sentence-length mean/variance, passive-voice ratio, nominalization density (-tion/-ment/-ness/-ity suffix rate), adverb density, dialogue ratio, sentence-opening variety, parallelism/anaphora markers, and readability.
  - Filter by pattern tags (e.g., "long periodic sentence," "anaphora," "free indirect discourse") from heuristics or a one-time offline LLM labeling pass.
  - Use embeddings only to tie-break or to bring topically adjacent examples closer.
  - Use BM25 for explicit keyword queries.
  - Combine hybrid results with reciprocal rank fusion (RRF).

  Passive and nominalization detection can run in-app with Apple `NLTagger` part-of-speech tags, or offline with spaCy.
- **Budgets, my arithmetic for 300k passages:**

  | Component | Estimate |
  |---|---|
  | 384-dim float32 embeddings | ≈ 460 MB |
  | int8 embeddings | ≈ 115 MB |
  | binary embeddings | ≈ 14 MB |
  | Text | ≈ 60–100 MB |
  | FTS5 index | ≈ 30–60% of text |
  | Feature columns | negligible |

  Brute-force int8 or binary scoring over 300k × 384 is a sub-100 ms scan on M-series CPUs, so ANN is optional. If a test confirms this, sqlite-vec's brute force is adequate. USearch helps above about 1M vectors or with tight memory, where it can memory-map or view from disk.
- **Shipping.** Bundle a read-only SQLite file in the app or as an on-demand download. Mark it read-only (`immutable=1` URI) to avoid write-ahead-log (WAL) files in the bundle.

### Gaps
- No on-device (Apple Silicon) benchmarks for sqlite-vec or USearch were found. Benchmark at the target size.
- The MTEB leaderboard was not consulted. Model quality rankings and exact model sizes are not verified here.
- MLXEmbedders' supported model list (bge/nomic/gte) was not confirmed. The repo pages could not be fetched.
- No published evaluation found of embedding models for *stylistic* rather than semantic similarity. This likely needs in-house evaluation, e.g., with style-embedding research models; not researched.

## Risks: archaic language, offensive content, attribution display

### Takeaway
All three risks are real and best handled at curation time: era and author filters, offensive-content screening with human review, and a per-passage metadata row (author, title, year, source) shown with every example.

### Cited Findings
- **Precedent for offensive content.** PG19 maps "offensive discriminatory words" to placeholder tokens, so mainstream corpus builders do treat offensive content in old texts as a problem. — [HF deepmind/pg19](https://huggingface.co/datasets/deepmind/pg19)
- **Era of the corpus.** The US cutoff confines the corpus to 1930 and earlier. A worldwide-safe build skews older still, toward authors who died by 1955. — [Cornell chart](https://guides.library.cornell.edu/copyright/publicdomain); [Duke CSPD](https://web.law.duke.edu/cspd/publicdomainday/2026/)
- **Spelling modernization.** Standard Ebooks modernizes spelling in some productions, and its output is CC0. — [standardebooks.org/about](https://standardebooks.org/about) (CC0 confirmed; the modernization policy itself is not confirmed on the fetched page)

### Inferences
- **Archaism.**
  - Weight later works (1880–1930: Wharton, James, Conrad, Woolf, Mansfield, Cather, Chesterton, Forster) and plain-style essayists.
  - Compute an "archaism score": rate of thee/thou/-eth/-st verb forms, long-s and obsolete spellings, and out-of-vocabulary rate against a modern wordlist. Down-rank high scores.
  - Prefer exemplars of structural patterns (rhythm, parallelism, concreteness), which transfer across eras better than lexical patterns.
- **Offensive content.** Run an offline slur/epithet lexicon plus a classifier over candidate passages. Exclude flagged passages instead of masking, since masked text is unusable as an exemplar. Some period racism is non-lexical (stereotyped dialect, framing), so plan a human-review pass of the top-served passages. Optionally show a "historical text" content note.
- **Attribution.** PD does not legally require attribution, but users need it for credibility and to look up context. Show author, work, year, and chapter for every example. Do not credit PG by name (trademark; see the legal section). Credit Standard Ebooks only if desired, since CC0 requires nothing. For translations, the translator's death year governs the copyright of the translation. Store translator plus original author and check both.

### Gaps
- No sources were fetched on offensive-content classifiers suited to 19th-century prose, or on how existing writing tools handle this.
- No user research was found on whether pre-1930 exemplars are useful to modern writers.
