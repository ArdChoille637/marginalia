# Contradiction-finder probe (research/18)

Build (Command Line Tools; deps from the SwiftPM cache via the copied Package.resolved):

    DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/contraprobe-build
    cp /Volumes/ExtSSD/Claude/marginalia-build/mlx.metallib /Volumes/ExtSSD/Claude/marginalia-build/contraprobe-build/release/

Run from this folder, with `HF_HUB_OFFLINE=1 HF_HUB_CACHE=/Volumes/ExtSSD/Models/huggingface/hub`:

    .../release/contraprobe embed            # Part A: retrieval, no model
    .../release/contraprobe judge [v2]       # Part B: gold.tsv (34 pairs I wrote)
    .../release/contraprobe sweep n=150 k=3 [v2] [emb=sentence]   # Part C: Paine, unseen

PD texts: /Volumes/ExtSSD/Claude/marginalia-build/pdtext (one paragraph per line).
