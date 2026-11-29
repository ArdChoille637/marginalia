# Rebuilding the prompt-test harness

The build kit lives on ExtSSD so a restart can't wipe it: `/Volumes/ExtSSD/Claude/marginalia-build/` (about 706 MB).

| Piece | Where | Check |
|---|---|---|
| mlx-swift 0.33.0 + submodules (MLX core 36969c0), patched with `"mlx-generated/metal"` in Cmlx `exclude:` | `local/mlx-swift` | `git submodule status` |
| `mlx.metallib` from `mlx_metal-0.32.4-py3-none-macosx_26_0_arm64.whl` (PyPI) | `mlx.metallib`, copied next to the binary | wheel `514df92d…`, metallib `c6d7a3fa…` (research/07) |
| Standard Ebooks texts (5 from research/15–16, plus Paine *Essays*, Wollstonecraft, Mill *Subjection*, Thoreau *Essays* from research/17), one paragraph per line (from `src/epub/text/*.xhtml` `<p>` elements) | `pdtext/` | valid UTF-8 |
| this harness (Package.swift + Sources) | `promptprobe/` | — |

Build: `cd promptprobe && DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release`, then copy `../mlx.metallib` into `.build/out/Products/Release/`.
`DEVELOPER_DIR` is needed while Xcode beta is selected: its `xcrun` fails to load (arm64 vs arm64e).

Run: `HF_HUB_OFFLINE=1 HF_HUB_CACHE=/Volumes/ExtSSD/Models/huggingface/hub .build/out/Products/Release/promptprobe <model> c6 …`
In zsh, write the flags out; don't put them in one variable (zsh doesn't split it, and the harness silently runs its default test).
