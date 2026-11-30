# Part A: retrieval (2026-11-30 02:56:41 +0000)

Pool: 355 sentences (55 gold + 300 decoys from Mill, *On Liberty*). For each contradiction pair, both directions, rank of the partner among all others (1 = nearest).

- **NLEmbedding.sentence**: recall@3 19/40, @5 27/40, @10 31/40, @20 33/40; embedding 355 sentences took 3.2 s
  - ranks: d1 5, d1 19, d2 1, d2 1, d3 1, d3 1, d4 16, d4 23, d5 2, d5 10, d6 2, d6 1, d7 1, d7 1, d8 6, d8 4, p1 1, p1 1, p2 28, p2 5, p3 1, p3 4, p4 1, p4 1, p5 40, p5 7, p6 5, p6 3, c1 1, c1 2, c2 4, c2 3, c3 197, c3 301, c4 5, c4 6, c5 2, c5 4, c6 327, c6 290
- **NLContextualEmbedding (mean of token vectors)**: recall@3 32/40, @5 33/40, @10 33/40, @20 35/40; embedding 355 sentences took 4.8 s
  - ranks: d1 1, d1 1, d2 1, d2 1, d3 1, d3 1, d4 1, d4 1, d5 1, d5 1, d6 1, d6 1, d7 1, d7 1, d8 1, d8 1, p1 1, p1 1, p2 1, p2 1, p3 1, p3 3, p4 1, p4 1, p5 1, p5 2, p6 1, p6 1, c1 5, c1 159, c2 24, c2 14, c3 39, c3 21, c4 1, c4 1, c5 1, c5 1, c6 15, c6 87
