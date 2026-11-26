# Editor Engineering for a Native macOS Writing App (SwiftUI shell, Swift 6, macOS 26/27)

Research date: 2026-11-26. All sources are public and unclassified. Most Apple-forum evidence is developer reports, not official Apple statements. Where a claim comes from a third-party guide or a search snippet, the notes say so.

**Overall recommendation (inference, details below):**
- **Editor:** An AppKit `NSTextView` with TextKit 2, wrapped in `NSViewRepresentable` inside the SwiftUI shell. Annotations are custom attributes on the text storage. Margin marks are a separate, layer-backed overlay positioned from `NSTextLayoutFragment` frames.
- **Fallback:** Keep a deliberate TextKit 1 path for very large documents. Don't rely on the SwiftUI `AttributedString` `TextEditor` for the main editor yet.
- **Storage:** Canonical plain Markdown files in a vault-style folder, which keeps Obsidian compatibility. Add a sidecar SQLite (GRDB) index for annotations, the habit profile, derived notes and full-text search. Daily snapshots go in a private git repo (libgit2 wrapper) or a simple content-addressed store, not `NSFileVersion`.
- **Build:** SwiftPM plus a hand-assembled `.app` is feasible for the app itself. MLX's Metal shaders need `xcodebuild` (full Xcode) or the CMake route.

---

## TextKit 2 on macOS: performance, custom attributes, margin rendering, gotchas and fallback triggers; viability of the SwiftUI rich-text TextEditor; open-source examples

### Takeaway
TextKit 2 `NSTextView` is the right default, but it has documented large-document problems: choppy scrolling, unstable height estimates and a scroller that jumps. These are viewport-layout trade-offs Apple calls "as-designed". Annotations are well served by custom attributes plus custom `NSTextLayoutFragment` drawing or layer overlays. The macOS 26 SwiftUI `TextEditor(text: Binding<AttributedString>)` is real but immature and doesn't expose what margin annotations need.

### Cited Findings

**TextKit 2 architecture and performance**
- TextKit 2 uses viewport-based layout. It lays out only visible fragments plus a small overscroll region, and Apple presents this as its performance strategy (WWDC21 "Meet TextKit 2", session 10061) — [WWDC21 10061](https://developer.apple.com/videos/play/wwdc2021/10061/?time=2068)
- Forum report: a TextKit 2 text view stutters and drops frames when scrolling about 1M characters, while TextKit 1 scrolls smoothly. The workaround is to touch `layoutManager` before setting text, which forces TextKit 1. A second poster, testing on macOS, says scrolling "degrades significantly" above about 3,000 lines and that 10,000 lines is "an absolute nightmare". Non-wrapping views were reportedly worse. Apple's TextKit 2 sample reportedly crashes on very large text from memory use. No Apple engineer replied — [Apple Dev Forums 729491](https://developer.apple.com/forums/thread/729491)
- Forcing layout to the end of a document with TextKit 2 took "seconds", while `NSTextView` and TextEdit did it near-instantly — [Apple Dev Forums 761364](https://developer.apple.com/forums/thread/761364)
- A custom `NSTextView` subclass on TextKit 2 computed the wrong document height on long documents, which blocked scrolling to the end. The stock `NSTextView` didn't show the problem — [Apple Dev Forums 795657](https://developer.apple.com/forums/thread/795657)
- TextKit 2 calls `NSTextLayoutFragment.draw` on every scroll step, which hurts performance — [Apple Dev Forums 797770](https://developer.apple.com/forums/thread/797770)
- `NSTextAttachment` images lag during TextKit 2 scrolling but not under TextKit 1 — [Apple Dev Forums 775509](https://developer.apple.com/forums/thread/775509)
- Marcin Krzyżanowski (STTextView author), "TextKit 2 – the promised land" (Aug 14, 2025), reports these problems:
  - In practice only `NSTextContentStorage` works, and elements must subclass `NSTextParagraph` or hit assertions.
  - There are bugs around the "extra line fragment".
  - `usageBoundsForTextContainer` is "unstable" and changes as you scroll, so the scroller jumps in size and position. Jumping to the end needs "fragile" viewport hacks.
  - Apple's forum reply calls this "as-designed", and TextEdit shows the same glitches.
  - He has "started to think" TextKit 2 may not be the best tool for editing UI. He gives no benchmarks.
  - Source: [krzyzanowski blog](https://blog.krzyzanowskim.com/2025/08/14/textkit-2-the-promised-land/); commentary at [Michael Tsai](https://mjtsai.com/blog/?p=48928)

**TextKit 1 fallback triggers**
- Reading `textView.layoutManager` (or the text container's `layoutManager`) on macOS 12+ switches the view permanently to TextKit 1 "compatibility mode". Apple DTS confirms this. The switch is one-way, a console message is logged, and `NSTextView.didSwitchToNSLayoutManagerNotification` fires — [Apple Dev Forums 729702](https://developer.apple.com/forums/thread/729702); [Apple Dev Forums 773382](https://developer.apple.com/forums/thread/773382); [NSTextView.layoutManager docs](https://developer.apple.com/documentation/appkit/nstextview/layoutmanager.md)
- Tables in the attributed string trigger fallback, and TextEdit flips to TextKit 1 when it opens a document with tables. Printing fell back before macOS 15; an Apple engineer says it no longer does from macOS 15 on — [Apple Dev Forums 833107](https://developer.apple.com/forums/thread/833107); [third-party fallback catalog](https://sitapix.github.io/apple-text/skills/apple-text-fallback-triggers/)
- Older third-party gutters and highlighters often touch `layoutManager` unconditionally, so audit your dependencies. The full trigger list isn't documented by Apple and varies by release. The catalog is third-party, so verify against the runtime notification — [third-party fallback catalog](https://sitapix.github.io/apple-text/skills/apple-text-fallback-triggers/)
- `NSTextView.shouldDrawInsertionPoint` doesn't work under TextKit 2. This matters for custom caret or typewriter work — [Apple Dev Forums 779461](https://developer.apple.com/forums/thread/779461)

**Custom attributes, highlights and margin annotations**
- **Custom fragment drawing:** subclass `NSTextLayoutFragment`, vend it from `NSTextLayoutManagerDelegate.textLayoutManager(_:textLayoutFragmentFor:in:)`, and override `draw(at:in:)`. Drawing before `super.draw` lands behind the glyphs.
  - Caveat: in `NSTextView` this custom drawing sits above the selection highlight. TextKit 1's `drawBackground(forGlyphRange:at:)` drew beneath it, and the poster found no TextKit 2 equivalent.
  - Source: [Apple Dev Forums 709127](https://developer.apple.com/forums/thread/709127)
- **Layer-based backgrounds:** an alternative is to create layers per fragment and per background run via the viewport controller's `configureRenderingSurfaceFor`, using `enumerateTextSegments(in:type:options:)` (`.highlight`/`.selection`) for the rects. It's unclear whether taking over `NSTextView`'s internal viewport delegate is safe — [Apple Dev Forums 709127](https://developer.apple.com/forums/thread/709127)
- **Overlays:** convert the point, get the fragment with `layoutFragment(for:)`, add a sublayer with a high `zPosition`.
- **Coordinate quirks:**
  - `layoutFragmentFrame` is in text-container coordinates, and `renderingSurfaceBounds` is relative to that frame.
  - Docs say `renderingSurfaceBounds` is flipped; in practice it appears not to be.
  - Line fragment `typographicBounds` is relative to the fragment vertically but to the container horizontally.
  - Overlay scrollers narrow the frames.
  - Source: [Apple Dev Forums 709127](https://developer.apple.com/forums/thread/709127)
- **Extra space:** override fragment properties to add spacing, for example `bottomMargin` — [Apple Dev Forums 682375](https://developer.apple.com/forums/thread/682375). Overriding `textLineFragments` is fraught — [Apple Dev Forums 732582](https://developer.apple.com/forums/thread/732582)
- **Drawing outside the frame:** content drawn beyond the fragment frame (for example a margin glyph) must be covered by an overridden `renderingSurfaceBounds`, or it gets clipped. This comes from a third-party guide; verify it — [third-party viewport rendering guide](https://claudskills.com/skills/txt-viewport-rendering/SKILL.md)
- **Background drawing bugs:** TextKit 2 background drawing has reported bugs — [Apple Dev Forums 773098](https://developer.apple.com/forums/thread/773098)
- **Rendering attributes:** `NSTextLayoutManager` has rendering-attribute APIs, but the search surfaced only `renderingAttributes(forLink:at:)` — [NSTextLayoutManager docs](https://developer.apple.com/documentation/appkit/nstextlayoutmanager.md)

**SwiftUI rich-text TextEditor (macOS 26)**
- `TextEditor(text: Binding<AttributedString>, selection: Binding<AttributedTextSelection>)` is available on macOS 26.0+ — [TextEditor init docs](https://developer.apple.com/documentation/swiftui/texteditor/init(text:selection:).md)
- WWDC25 session 280 ("Code-along: Cook up a rich text experience in SwiftUI with AttributedString") covers:
  - System formatting: bold, italic, underline, strikethrough, fonts, colours, kerning, tracking, baseline offset.
  - Line height, alignment and writing direction as separate `AttributedString` attributes.
  - Custom controls that act on the selection, and constraining formatting through `AttributedTextFormattingDefinition`.
  - Source: [WWDC25 280](https://developer.apple.com/videos/play/wwdc2025/280); [sample "Building rich SwiftUI text experiences"](https://developer.apple.com/tutorials/data/documentation/swiftui/building-rich-swiftui-text-experiences.md)
- Open problems reported in 2025 forum threads:
  - Attachments or tokens: unanswered — [Forums 787898](https://developer.apple.com/forums/thread/787898), [787792](https://developer.apple.com/forums/thread/787792)
  - Detecting link taps — [Forums 805808](https://developer.apple.com/forums/thread/805808)
  - Implementing lists — [Forums 812732](https://developer.apple.com/forums/thread/812732)
  - Bold/italic toggling issues — [Forums 795644](https://developer.apple.com/forums/thread/795644)
  - Export and restore round-tripping; the answer points to `AttributedTextFormatting.Transferable` — [Forums 804441](https://developer.apple.com/forums/thread/804441)
- A third-party guide calls the API "less battle-tested" and still in flux across Xcode point releases. It recommends the AppKit/UIKit representable as the safer choice — [third-party TextEditor guide](https://sitapix.github.io/apple-text/skills/apple-text-texteditor-26)

**Open-source references**
- **STTextView** (krzyzanowskim):
  - A TextKit 2 reimplementation of `NSTextView`/`UITextView` with its own `NSTextLayoutManager`/`NSTextContentStorage` subclasses and custom fragments.
  - Requirements: macOS 14+, iOS 16+, Xcode 26+.
  - Features: line height, gutter/line numbers, multi-cursor, spelling/grammar, a plugin system including **Plugin-Annotations (anchored annotations)** and TreeSitter/Neon highlighting, and a SwiftUI wrapper.
  - License: **GPL-3.0, with a commercial license available**. This matters if the app is closed source.
  - No benchmarks published. The author keeps a list of TextKit bugs reported to Apple.
  - Source: [STTextView GitHub](https://github.com/krzyzanowskim/STTextView)
- **CodeEditTextView** (CodeEdit):
  - MIT, pure-Swift `NSView` with its own line layout, not TextKit 2 (the repo is tagged "coretext").
  - Claims "extremely fast initial layout" and large-document support.
  - No RTL, no custom layout elements, no parity with `NSTextView`. The README says it isn't a general `NSTextView` replacement.
  - Source: [CodeEditTextView GitHub](https://github.com/CodeEditApp/CodeEditTextView)

### Inferences
- **For a prose app (100k+ words ≈ 600k chars):** stock `NSTextView` with TextKit 2 is probably acceptable when wrapping is on and there are few attachments. It's near the range where forum reports describe stutter (about 1M chars, or 3k+ lines on macOS), so benchmark early with a 150k-word manuscript.
- **Fallback design:** structure the app as one document per chapter or scene file (Scrivener-style) so no single view holds the whole manuscript. If one file must be huge, force TextKit 1 deliberately (access `layoutManager` at creation) rather than being demoted accidentally later. TextKit 1 also gives `drawBackground(forGlyphRange:)` and temporary attributes for highlights.
- **Annotation architecture:**
  1. Store annotations as model objects with anchors (stable IDs plus text ranges, re-anchored on edits).
  2. Mirror them into the text storage as a custom `NSAttributedString.Key` (for example `.marginaliaAnnotationID`) so ranges follow edits automatically.
  3. Draw inline underlines or highlights in an `NSTextLayoutFragment` subclass.
  4. Render margin marks in a sibling overlay view in the scroll view's document view, positioned from `textLayoutManager.textLayoutFragment(for:)` frames and updated on viewport layout. This avoids clipping fights with `renderingSurfaceBounds` and keeps the marks clickable as real views.
  - Lean on STTextView's Plugin-Annotations design as a reference. Copying its code makes the app GPL unless a commercial license is bought.
- **Don't use the SwiftUI `AttributedString` TextEditor** for the main editor in a macOS 26/27 app with margin annotations. It has no fragment or geometry access, which annotations need. It's fine for small rich fields such as annotation bodies and notes.

### Gaps
- No primary benchmark numbers (frame time, memory) for TextKit 2 `NSTextView` at 100k words on macOS 26/27. Only anecdotes were found.
- I found nothing on macOS 27-specific TextKit changes, or any WWDC 2026 TextKit session. I didn't search for macOS 27 changes specifically.
- Runestone (iOS-only, tree-sitter based) and ChimeHQ libraries (Neon, TextFormation, TextViewPlus) weren't fetched. Neon appears only as an STTextView plugin. Check their current status directly.
- Performance of the SwiftUI rich `TextEditor` on large text is undocumented.

---

## Themeable "soft" UI: fonts, line height, margins, typewriter scrolling, focus mode

### Takeaway
Fonts, line height and margins are standard `NSParagraphStyle`/`NSTextView` properties. Typewriter scrolling is done by adding overscroll (a content inset) and re-centring the caret after each selection change. Focus mode is per-paragraph or per-sentence dimming via foreground-colour attributes, suspended while the user selects or scrolls.

### Cited Findings
- **Overscrolling technique:** Christian Tietze's write-up, "Typewriter Mode: Adding Overscrolling to the Text View", covers the core trick of letting the last line scroll to the fixed caret position — [christiantietze.de](https://christiantietze.de/posts/2017/07/typewriter-mode-overscrolling/). The companion repo CleanCocoa/Typewriter-Modes (2017, inactive) is a reference implementation for macOS text views — [Typewriter-Modes](https://www.github.com/CleanCocoa/Typewriter-Modes/issues)
- **Bike (Hog Bay):** typewriter mode keeps the caret at a fixed height (top, centre or bottom options) and scrolls the text past it — [Bike guide](https://www.hogbaysoftware.com/bike/guide/using-bike/editor-view-settings)
- **Obsidian Typewriter Mode plugin:** configurable offset, and paragraph dimming pauses during scroll and selection — [obsidian-typewriter-mode](https://github.com/davisriedel/obsidian-typewriter-mode)
- **iA Writer focus mode:** highlights the current sentence or paragraph and dims the rest — [iA Writer Focus Mode](https://ia.net/writer/support/editor/focus-mode/focus-mode-mac)
- **Line height in SwiftUI:** in the SwiftUI rich-text stack, line height is an independent `AttributedString` attribute — [WWDC25 280](https://developer.apple.com/videos/play/wwdc2025/280)
- **Custom caret:** `shouldDrawInsertionPoint` is broken under TextKit 2 — [Forums 779461](https://developer.apple.com/forums/thread/779461)

### Inferences
- **Theme model:** a `Theme` struct (font family/size, line-height multiple, paragraph spacing, text width in characters, colour tokens for light and dark) applied as `typingAttributes`. Restyle the whole storage only on theme change.
- **Measure and margins:** constrain the text container width to about 60–75 characters and centre it with `textContainerInset` for "soft" margins. The margin-annotation gutter lives in the leftover space.
- **Focus-mode dimming:** prefer presentation-only attributes so dimming never dirties the document or undo stack. Under TextKit 2 that means `NSTextLayoutManager` rendering attributes (`setRenderingAttributes`), or colour adjustment in the custom fragment's `draw`.
- **Custom fonts:** bundle them in the app's Resources and register with `CTFontManagerRegisterFontsForURL`, or `ATSApplicationFontsPath` in Info.plist.

### Gaps
- I found no maintained open-source TextKit 2 typewriter or focus-mode implementation for macOS.
- I didn't confirm `NSTextLayoutManager.setRenderingAttributes` behaviour on macOS 26 from a primary source. Only the link variant surfaced.

---

## Storage: Markdown files vs FileWrapper package vs SQLite (GRDB); annotations, habit profile and derived notes; daily snapshots and diffs

### Takeaway
Use plain `.md` files as the source of truth for portability, sync and Obsidian compatibility. Keep app-only data (annotations, habit profile, derived notes, FTS index) in a GRDB SQLite sidecar, with annotations also exportable to a human-readable sidecar. For overnight "diff the day" jobs, use a private git repo through a maintained libgit2 wrapper (or a minimal content-addressed store). `NSFileVersion` is unsuitable as the snapshot store.

### Cited Findings
- **GRDB.swift:** "A toolkit for SQLite databases, with a focus on application development". MIT license, about 8.8k stars, actively maintained — [GRDB GitHub](https://github.com/groue/GRDB.swift)
- **GRDB 7:** released January 2025. Its headline improvement is better Swift 6 concurrency integration, with migration and Swift Concurrency guides — [Swift Forums "GRDB 7 is out"](https://forums.swift.org/t/grdb-7-is-out/77465); [GRDB 7 beta](https://forums.swift.org/t/grdb-7-beta/75018)
  - ValueObservation schedules on the main actor by default in 7.0, with async sequences (`observation.values(in:)`) — [changelog mirror](https://www.mintlify.com/groue/GRDB.swift/resources/changelog)
  - FTS5 has been enabled by default since 6.7.0 — [GRDB 6.7.0 announcement](https://forums.swift.org/t/new-release-grdb-6-7-0/63217)
  - A Swift Package Index build references v7.11.1, so 7.x is ongoing — [SPI build](https://swiftpackageindex.com/builds/8DA6AA99-F85B-41F6-9402-22CCB7138D2C)
- **NSFileVersion local versions:** created by the document architecture or explicitly by the app, and stored in a local version database tied to the original file. "Many file actions result in loss of all previous versions." — [NSFileVersion docs](https://developer.apple.com/documentation/foundation/nsfileversion.md); [Eclectic Light 2022](https://eclecticlight.co/2022/08/05/how-macos-versions-help-you-recover-from-errors/)
  - iCloud-edited documents don't get shared version history, only local versions plus the synced latest; version handling has been unreliable — [Eclectic Light 2018](https://eclecticlight.co/2018/10/06/document-versions-are-now-preserved-by-icloud-unreliably/)
  - Non-NSDocument apps must add version support themselves — [cocoa-dev 2011](https://lists.apple.com/archives/cocoa-dev/2011/Sep/msg00661.html); [NSDocument.preservesVersions](https://developer.apple.com/documentation/appkit/nsdocument/preservesversions.md)
- **libgit2 Swift wrappers:**
  - The original SwiftGit2 is described as "not very actively maintained" (a dated claim) — [MiniGit](https://github.com/mssun/MiniGit)
  - **SwiftGitX**: a modern SwiftPM libgit2 wrapper with no external dependencies; last push 2025-12-01 per a third-party index — [SwiftGitX on SPI](https://swiftpackageindex.com/ibrahimcetin/SwiftGitX); [ecosyste.ms](https://awesome.ecosyste.ms/projects/github.com%2Fibrahimcetin%2FSwiftGitX)
  - **swift-libgit2**: full low-level bindings, with a 1.0.1 release dated 2026-01-04 — [swift-libgit2 SPI](https://swiftpackageindex.com/Formkunft/swift-libgit2/information-for-package-maintainers)
  - **static-libgit2**: ships libgit2 as an XCFramework — [static-libgit2](https://relatedrepos.com/gh/bdewey/static-libgit2)

### Inferences
- **Option comparison:**
  - **Markdown files:** best for portability, Obsidian, Syncthing or iCloud sync, and git diffs. The downside is that annotations need anchors that survive external edits.
  - **FileWrapper package** (`.marginalia` bundle holding `text.md` + `annotations.json`): atomic and self-contained, but invisible to Obsidian (it's opaque as a folder unless the extension is unregistered) and awkward for sync conflict merges.
  - **SQLite-only:** fast and queryable, with no portability and binary diffs.
- **Recommended hybrid:**
  - Vault folder of `.md` files.
  - Optional YAML frontmatter for stable doc IDs.
  - Annotations stored in GRDB keyed by doc ID, with anchors as character offsets plus a quoted-text and context fingerprint, W3C Web Annotation "TextQuoteSelector"-style, so they re-anchor after edits made in Obsidian.
  - Periodic export to `.marginalia/annotations/<doc-id>.json` or an Obsidian-readable `.md` so data isn't trapped.
  - Habit profile and derived notes in GRDB; derived notes can also be written out as `.md` into a subfolder for Obsidian.
- **Snapshots:**
  - Run a nightly job: `git add -A && git commit` into a repo whose work tree is the vault, or a separate bare repo with `--git-dir`/`--work-tree` so `.git` stays out of Obsidian's or the sync tool's way. Diff HEAD~1..HEAD per file for "the day's writing". Word-level diff can be done in Swift; libgit2 diffs are line-based.
  - Simplest dependency-free alternative: content-addressed snapshots, i.e. SHA-256 blobs in `snapshots/objects/` plus a daily JSON manifest of path→hash, with diffs computed in-app. This is a few hundred lines and has no C dependency.
  - Shelling out to `/usr/bin/git` (shipped with the Command Line Tools) is also viable for a personal tool, but not inside a sandboxed App Store build.
  - Avoid `NSFileVersion` as the snapshot mechanism because of the version loss on file moves and iCloud and the non-NSDocument setup it would need. It can stay as a bonus "Revert To" feature only.

### Gaps
- I found no primary source comparing Obsidian's behaviour with app-private hidden folders or with sidecar files. The suggested `.marginalia/` hidden-folder convention needs checking against Obsidian's ignore behaviour.
- I didn't verify whether SwiftGitX and swift-libgit2 build cleanly under Swift 6 strict concurrency.
- I found no source on W3C annotation selectors in Swift apps. The selector suggestion rests on general knowledge, not a fetched source.

---

## Building a SwiftUI macOS app with SwiftPM + Command Line Tools only; signing; Metal/MLX limits

### Takeaway
A SwiftUI `.app` can be produced without Xcode: `swift build -c release`, then assemble `Contents/{MacOS,Resources,Info.plist}` by script and `codesign`. Notarization uses `notarytool`, which may need verification under CLT-only. The hard blocker is Metal: MLX-Swift states SwiftPM "cannot build the Metal shaders", so MLX needs `xcodebuild` (full Xcode plus the Metal toolchain) or the CMake/Ninja build.

### Cited Findings
- **Bundle assembly:** SwiftPM doesn't generate an Info.plist or app bundle. The community recipe is `swift build -c release`, copy the binary into `X.app/Contents/MacOS/`, write `Contents/Info.plist` (bundle ID, version, icon, display name), and copy resources — [samasaur1 blog](https://samasaur1.github.io/blog/graphical-macos-apps-with-spm); [Swift Forums 64409](https://forums.swift.org/t/building-an-app-from-a-swift-package-manager-executable-for-macos/64409); [Swift Forums Info.plist thread](https://forums.swift.org/t/swift-package-manager-use-of-info-plist-use-for-apps/6532)
- **Packaging script:** a published packaging skill provides a `package_app.sh` that builds, assembles the bundle, generates the plist via heredoc, and verifies with `codesign -dv --verbose=4` and `spctl --assess`. It's third-party — [Dimillian macos-spm-app-packaging](https://raw.githubusercontent.com/dimillian/skills/HEAD/macos-spm-app-packaging/SKILL.md)
- **Embedded plist:** an Info.plist can be embedded in a bare executable with `-sectcreate __TEXT __info_plist` via `unsafeFlags`. This is for tools, not full bundles — [Swift Forums 64409](https://forums.swift.org/t/building-an-app-from-a-swift-package-manager-executable-for-macos/64409)
- **MLX-Swift README:**
  - "SwiftPM (command line) cannot build the Metal shaders so the ultimate build has to be done via Xcode"
  - "`xcodebuild` can and it can be used to do command line builds" (e.g. `xcodebuild build -scheme … -destination 'platform=OS X'`)
  - Alternative: a CMake + Ninja build with the Metal backend as the macOS default.
  - Requires `git submodule update --init --recursive`.
  - Source: [ml-explore/mlx-swift](https://github.com/ml-explore/mlx-swift)
- **Package.swift mechanism:** MLX's Package.swift uses a `PrepareMetalShaders` build-tool plugin and excludes the kernels from the plain build — [mlx-swift Package.swift](https://fr.github.com/ml-explore/mlx-swift/blob/main/Package.swift)
- **Metal with SwiftPM generally:** a Swift Forums poster couldn't get Metal file compilation working with SwiftPM without Xcode — [Swift Forums 75148](https://forums.swift.org/t/support-compiling-metal-files-with-swiftpm/75148)
- **Xcode 26 Metal toolchain:** the Metal toolchain is a separate download, and `xcodebuild` can fail to find it on command-line builds — [Apple Dev Forums 787221](https://developer.apple.com/forums/thread/787221?answerId=848139022)
- **Python MLX precedent:** for the Python MLX source build, CLT alone was insufficient, and installing full Xcode plus `xcode-select` fixed it — [mlx issue 103](https://github.com/ml-explore/mlx/issues/103)

### Inferences
- **Editor app:** SwiftPM-only is fine. Use a `Makefile`/`package_app.sh` that builds, assembles the bundle, ad-hoc signs (`codesign --force --deep -s - X.app`) for local use, or signs with a Developer ID plus hardened runtime and entitlements for distribution.
- **Sandbox and git:** the sandbox and security-scoped bookmarks for a user-chosen vault folder need an entitlements file passed to `codesign --entitlements`. The sandbox also blocks shelling out to `/usr/bin/git`, which argues for libgit2 or content-addressed snapshots if sandboxed.
- **On-device MLX:** pick one route:
  - (a) Install full Xcode once and invoke `xcodebuild` from scripts (still no IDE use).
  - (b) Build MLX via CMake into a static lib or `.metallib` and link it.
  - (c) Run MLX out of process (a Python `mlx-lm` server or CLI the app talks to over localhost/XPC). This keeps the app build CLT-only.
- **Asset catalogs:** these (and the `actool`-compiled icon) need Xcode tools. A plain `.icns` in Resources plus `CFBundleIconFile` avoids that.

### Gaps
- I couldn't confirm that `notarytool` and `stapler` are present in a Command Line Tools-only install on macOS 26/27. Check with `xcrun --find notarytool`.
- I couldn't confirm from a primary source whether the MLX CMake route compiles `.metal` kernels with only the CLT, since the `metal` compiler normally ships with Xcode or the separate Metal toolchain. Treat it as unverified.
- I found nothing on whether Swift 6 SwiftPM (2026) added first-class Metal resource compilation.
