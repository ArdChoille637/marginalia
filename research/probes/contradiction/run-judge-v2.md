# Part B: judge on the gold set (2026-11-30 03:17:55 +0000)

Zero-shot, grammar-constrained Gemma 4 E4B. `raw` = the model's verdict; `shown` = after the Swift rule (same_subject = yes, authors_own_claims = yes, both_can_be_true ≠ yes).

| id | gold | raw | shown | same | own | both true | subjects |
|---|---|---|---|---|---|---|---|
| d1 | direct | contradiction | direct | opposite | yes | does nothing for learning | |
| d2 | direct | contradiction | direct | opposite | yes | fallen every year since 2015. Crime in the city has risen steadily since 2015. | |
| d3 | direct | contradiction | no | opposite | yes | safest source of electricity we have. vs most dangerous way to make electricity. | |
| d4 | direct | contradiction | direct | opposite | yes | less done when they work from home | |
| d5 | direct | contradiction | direct | opposite | yes | should stay open on Sundays. There is no good reason to open the library on Sundays. | |
| d6 | direct | contradiction | direct | opposite | yes | harms the very tenants it is meant to protect | |
| d7 | direct | contradiction | no | opposite | yes | measure what students actually know. vs tell us nothing about what students know. | |
| d8 | direct | contradiction | direct | opposite | yes | structurally sound and needs no repairs. vs. unsafe and must be closed for repairs. | |
| p1 | partial | contradiction | direct | opposite | yes | Some students gain little from studying a second language. | |
| p2 | partial | no | no | exception | yes | at all times | |
| p3 | partial | contradiction | no | opposite | yes | lonelier | |
| p4 | partial | contradiction | direct | opposite | yes | went up after the new policy | |
| p5 | partial | contradiction | direct | opposite | yes | A small tax on sugary drinks would be worth it. | |
| p6 | partial | contradiction | direct | opposite | yes | maths scores fell slightly | |
| c1 | contextual | contradiction | no | opposite | yes | build the stadium | |
| c2 | contextual | contradiction | direct | opposite | yes | Money spent on smaller classes would do more good spent on teachers' pay. | |
| c3 | contextual | no | no | circumstance | yes | no | |
| c4 | contextual | contradiction | direct | opposite | yes | the government must cap the price of food | |
| c5 | contextual | contradiction | no | opposite | yes | free to choose their own books. vs Parents must decide what their young children read. | |
| c6 | contextual | contradiction | direct | opposite | yes | grow upward, not outward. / Tall buildings ruin the character of old neighbourhoods. | |
| n1 | no | no | no | supports | yes |  | |
| n2 | no | no | no | supports | yes |  | |
| n3 | no | no | no | supports | yes |  | |
| n4 | no | no | no | unrelated | yes |  | |
| n5 | no | no | no | unrelated | no |  | |
| n6 | no | no | no | supports | yes |  | |
| n7 | no | no | no | unrelated | yes |  | |
| n8 | no | no | no | unrelated | yes |  | |
| n9 | no | no | no | unrelated | yes |  | |
| n10 | no | no | no | unrelated | yes |  | |
| n11 | no | no | no | unrelated | yes |  | |
| n12 | no | no | no | exception | yes | under thirty percent | |
| n13 | no | no | no | unrelated | no |  | |
| n14 | no | contradiction | no | opposite | yes | does nothing for learning | |

**raw:** caught 18/20 ( direct 8/8; partial 5/6; contextual 5/6 ), false alarms 1/14, grade exactly right 0/20

**shown:** caught 13/20 ( direct 6/8; partial 4/6; contextual 3/6 ), false alarms 0/14, grade exactly right 6/20

34 pairs in 67 s (2.0 s each).
