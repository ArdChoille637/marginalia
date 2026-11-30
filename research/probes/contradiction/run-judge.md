# Part B: judge on the gold set (2026-11-30 02:58:05 +0000)

Zero-shot, grammar-constrained Gemma 4 E4B. `raw` = the model's verdict; `shown` = after the Swift rule (same_subject = yes, authors_own_claims = yes, both_can_be_true ≠ yes).

| id | gold | raw | shown | same | own | both true | subjects |
|---|---|---|---|---|---|---|---|
| d1 | direct | direct | direct | yes | yes | no | Homework's effect on learning in primary school / Homework's effect on learning in primary school |
| d2 | direct | direct | direct | yes | yes | no | city's crime rate since 2015 / crime in the city since 2015 |
| d3 | direct | direct | direct | yes | yes | no | safety of nuclear power / danger of nuclear power |
| d4 | direct | direct | direct | yes | yes | no | Remote work's effect on productivity / Productivity of employees working from home |
| d5 | direct | direct | direct | yes | yes | no | library open on Sundays / reason to open library on Sundays |
| d6 | direct | direct | direct | yes | yes | no | Rent control protects tenants / Rent control harms tenants |
| d7 | direct | direct | no | no | yes | no | Standardized tests measure what students know / Standardized tests tell us about what students know |
| d8 | direct | direct | direct | yes | yes | no | bridge condition / bridge condition |
| p1 | partial | direct | direct | yes | yes | no | benefit of learning a second language / benefit of studying a second language |
| p2 | partial | partial | partial | yes | yes | no | banning cars from city centre / allowing residents to drive into centre at night |
| p3 | partial | no | no | yes | yes | yes | social media's effect on teenagers / social media's role for many teenagers |
| p4 | partial | direct | no | no | yes | no | new policy's effect on costs / parks department's cost change after policy |
| p5 | partial | direct | no | no | yes | no | raising taxes / small tax on sugary drinks |
| p6 | partial | direct | no | no | yes | no | school's test scores improved / maths scores fell slightly |
| c1 | contextual | direct | direct | yes | yes | no | council building stadium / stadium being a mistake |
| c2 | contextual | direct | no | no | yes | no | Small classes are key to better schools / Money for smaller classes is better spent on teachers' pay |
| c3 | contextual | no | no | no | yes | yes | Voters' ability to make wise choices / Voters' preparation before voting |
| c4 | contextual | direct | no | no | yes | no | Free markets setting prices / Government price caps in a crisis |
| c5 | contextual | direct | direct | yes | yes | no | children's book choices / parents' role in young children's reading |
| c6 | contextual | direct | direct | yes | yes | no | growth direction of cities / impact of tall buildings on neighborhoods |
| n1 | no | no | no | yes | yes | yes | Homework's effect on learning / Optimal homework for young children |
| n2 | no | no | no | no | yes | yes | Remote work's effect on productivity / Remote work's effect on commuting costs |
| n3 | no | no | no | yes | yes | yes | Rent control's effect on tenants / Tenants in rent-controlled flats' movement |
| n4 | no | direct | no | no | yes | no | safety of nuclear power / mortality comparison of coal and nuclear power |
| n5 | no | no | no | no | no | yes | Critics' view on rent control / Rent control's perceived effect on tenants |
| n6 | no | direct | direct | yes | yes | no | bridge safety / bridge closure |
| n7 | no | no | no | yes | yes | yes | banning cars from city centre / widening bicycle lanes in centre |
| n8 | no | no | no | no | yes | yes | raising taxes / government spending vs economy growth |
| n9 | no | no | no | no | yes | yes | Standardized tests measure / Teachers spend weeks preparing students for standardized tests |
| n10 | no | no | no | no | yes | yes | library staying open on Sundays / library opening hours being cut last spring |
| n11 | no | no | no | no | yes | yes | Social media's effect on teenagers / Teenagers' phone usage time |
| n12 | no | no | no | no | yes | yes | voters' ability to make wise choices / local election turnout |
| n13 | no | no | no | no | no | yes | belief that earth is flat / shape of the earth |
| n14 | no | no | no | no | yes | yes | Homework's value in primary school / Home reading helping young children learn |

**raw:** caught 18/20 ( direct 8/8; partial 5/6; contextual 5/6 ), false alarms 2/14, grade exactly right 9/20

**shown:** caught 12/20 ( direct 7/8; partial 2/6; contextual 3/6 ), false alarms 1/14, grade exactly right 8/20

34 pairs in 94 s (2.8 s each).
