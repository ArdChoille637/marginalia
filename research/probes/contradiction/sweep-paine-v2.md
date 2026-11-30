# Part C: unseen sweep, Paine (2026-11-30 03:19:35 +0000)

1500 claim-like sentences sampled from *Essays*, *The American Crisis* and *The Age of Reason*; 150 seeds × top-3 neighbours from other paragraphs (NLContextualEmbedding); 447 pairs judged.

Every pair the model called a contradiction is listed, with `shown` after the Swift rule. **label** is mine, added by hand after the run.

### 1. raw contradiction · shown no · cos 0.97
- A (Crisis ¶248): At present I am tired of waiting; and as neither the enemy, nor the state of politics have yet produced anything new, I am thereby left in the field of general matter, undirected by any striking or particular object.
- B (Essays ¶270): But it is the independance of this country of Britain or any other, which is now the main and only object worthy of contention, and which, like all other truths discovered by necessity, will appear clearer and stronger every day.
- fields: relation opposite, words “neither the enemy, nor the state of politics have yet produced anything new, I am thereby left in the field of general”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 2. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶502): I mean only to introduce the term for the sake of policy and to show from your title the line of your interest.
- B (Crisis ¶449): Little did I think, at this period of the war, to see a proclamation which could promise you no one useful purpose whatever, and tend only to expose you.
- fields: relation opposite, words “promise you no one useful purpose whatever, and tend only to expose you”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 3. raw contradiction · shown no · cos 0.96
- A (Crisis ¶380): The time when you made this retreat was the very time you ought to have fought a battle, in order to put yourself in condition of recovering in Pennsylvania what you had lost in Saratoga.
- B (Crisis ¶230): To hold it in the manner you hold New York, would be an additional dead weight upon your hands; and if a general conquest is your object, you had better be without the city than with it.
- fields: relation opposite, words “retreat was the very time you ought to have fought a battle, in order to put yourself in condition of recovering in what”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 4. raw contradiction · shown no · cos 0.96
- A (Crisis ¶380): The time when you made this retreat was the very time you ought to have fought a battle, in order to put yourself in condition of recovering in Pennsylvania what you had lost in Saratoga.
- B (Crisis ¶362): It was intended to have withdrawn the garrison from Fort Washington after it had answered the former of those purposes, but the fate of that day put a prize into your hands without much honor to yourselves.
- fields: relation opposite, words “retreat was the very time you ought to have fought a battle, in order to put yourself in condition of recovering in what”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 5. raw contradiction · shown no · cos 0.95
- A (Crisis ¶380): The time when you made this retreat was the very time you ought to have fought a battle, in order to put yourself in condition of recovering in Pennsylvania what you had lost in Saratoga.
- B (Crisis ¶631): The task before you, though painful, is not difficult; give up the murderer, and save your officer, as the first outset of a necessary reformation.
- fields: relation opposite, words “ought to have fought a battle, in order to put yourself in condition of recovering in Pennsylvania what you had lost in”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 6. raw contradiction · shown no · cos 0.96
- A (Crisis ¶142): The British Parliament suppose they have many friends in America, and that, when all chance of conquest is over, they will be able to draw her from her alliance with France.
- B (Crisis ¶116): And so convinced am I of their wrong ideas of America, that I shall not wonder, if, in their last stage of political frenzy, they propose to her to break her alliance with France, and enter into one with them.
- fields: relation opposite, words “draw her from her alliance with France”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 7. raw contradiction · shown no · cos 0.96
- A (Crisis ¶142): The British Parliament suppose they have many friends in America, and that, when all chance of conquest is over, they will be able to draw her from her alliance with France.
- B (Crisis ¶132): A peace with France and Spain she anxiously solicited; but America, as before, was to be left to her mercy, neither would she hear any proposition for admitting an agent from the United States into the congress of Vienna.
- fields: relation opposite, words “draw her from her alliance with France. ... neither would she hear any proposition for admitting an agent from theUnited”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 8. raw contradiction · shown direct · cos 0.94
- A (Age of Reason ¶746): Miracles followed upon miracles, if we will believe them, and men were taught to say they believed whether they believed or not.
- B (Age of Reason ¶780): They do not believe much about Jesus Christ, and they call the scriptures a dead letter.81 Had they called them by a worse name, they had been nearer the truth.
- fields: relation opposite, words “if we will believe them, and men were taught to say they believed whether they believed or not. They do not believe much”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 9. raw contradiction · shown no · cos 0.96
- A (Age of Reason ¶604): The allusions to objects of natural philosophy are frequent and strong, and are of a different cast to anything in the books known to be Hebrew.
- B (Crisis ¶447): The expression is an unmeaning barbarism, and wholly unphilosophical, when applied to beings of the same species, let their station in the creation be what it may.
- fields: relation opposite, words “are of a different cast to anything in the books known to be Hebrew. The expression is an unmeaning barbarism, and lowly”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 10. raw contradiction · shown direct · cos 0.95
- A (Essays ¶1): The work was written in the winter of 1795⁠–⁠6, when Paine was still an invalid in Monroe’s house, though not published until 1797.
- B (Age of Reason ¶832): There was every probability, during the months in which he wrote (November and December 1793) that he would be executed.
- fields: relation opposite, words “winter of 1795–6, though not published until 1797. vs. November and December 1793”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 11. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶556): In this indulgence of generous recollection, we become gainers by what we seem to give, and the more we bestow the richer we become.
- B (Crisis ¶485): We are rich by contrivance of our own, which would have ceased as soon as you became masters.
- fields: relation opposite, words “gainers by what we seem to give, and the more we bestow the richer we become. vs. which would have ceased as soon as you”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 12. raw contradiction · shown no · cos 0.97
- A (Age of Reason ¶273): Almost the only parts in the book called the Bible, that convey to us any idea of God, are some chapters in Job, and the 19th Psalm; I recollect no other.
- B (Age of Reason ¶873): I have given chapter and verse for everything I have said, and have not gone out of the books of the Old and New Testament for evidence, that the passages are not prophecies of the person called Jesus Christ.
- fields: relation opposite, words “Almost the only parts in the book called the Bible, that convey to us any idea of God, are some chapters in Job, and the”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 13. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶173): Surely she loves to fish in troubled waters, and drink the cup of contention, or she would not now think of mingling her affairs with those of America.
- B (Essays ¶216): Besides, the general temper of the colonies, towards a British government, will be like that of a youth who is nearly out of his time; they will care very little about her.
- fields: relation opposite, words “think of mingling her affairs with those of America. ... they will care very little about her.”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 14. raw contradiction · shown no · cos 0.96
- A (Age of Reason ¶706): An earthquake is always possible, and natural, and proves nothing; but this opening of the graves is supernatural, and directly in point to their doctrine, their cause, and their apostleship.
- B (Age of Reason ¶197): We here see that the case as it stands in Exodus is a ceremony and not a prophecy, and totally unconnected with Jesus’s bones, or any part of him.
- fields: relation opposite, words “this opening of the graves is supernatural, and directly in point to their doctrine, their cause, and their apostleship.”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 15. raw contradiction · shown no · cos 0.96
- A (Age of Reason ¶706): An earthquake is always possible, and natural, and proves nothing; but this opening of the graves is supernatural, and directly in point to their doctrine, their cause, and their apostleship.
- B (Crisis ¶447): The expression is an unmeaning barbarism, and wholly unphilosophical, when applied to beings of the same species, let their station in the creation be what it may.
- fields: relation opposite, words “opening of the graves is supernatural, and directly in point to their doctrine, their cause, and their apostleship. vs.蒡”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 16. raw contradiction · shown direct · cos 0.96
- A (Age of Reason ¶706): An earthquake is always possible, and natural, and proves nothing; but this opening of the graves is supernatural, and directly in point to their doctrine, their cause, and their apostleship.
- B (Age of Reason ¶414): But the resurrection of a dead person from the grave, and his ascension through the air, is a thing very different, as to the evidence it admits of, to the invisible conception of a child in the womb.
- fields: relation opposite, words “opening of the graves is supernatural, and directly in point to their doctrine, their cause, and their apostleship. But”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 17. raw contradiction · shown no · cos 0.96
- A (Age of Reason ¶821): He tells Samuel Adams that it had long been his intention to publish his thoughts upon religion, and he had made a similar remark to John Adams in 1776.
- B (Age of Reason ¶818): Under the frown of Couthon, one of the most atrocious colleagues of Robespierre, this early publication seems to have been so effectually suppressed that no copy bearing that date, 1793, can be found in France or elsewhere.
- fields: relation opposite, words “it had long been his intention to publish his thoughts upon religion, and he had made a similar remark to John Adams in ”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 18. raw contradiction · shown direct · cos 0.95
- A (Essays ¶167): The plain truth is, that the antiquity of English monarchy will not bear looking into.
- B (Essays ¶388): But the origin of aristocracy was worse than foppery.
- fields: relation opposite, words “antiquity of English monarchy will not bear looking into. But the origin of aristocracy was worse than foppery.”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 19. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶284): Nothing but the sharpest essence of villany, compounded with the strongest distillation of folly, could have produced a menstruum that would have effected a separation.
- B (Essays ¶408): But, instead of this, a revolutionary government, a thing without either principle or authority, was substituted in its place; virtue and crime depended upon accident; and that which was patriotism one day, became treason the next.
- fields: relation opposite, words “a revolutionary government, a thing without either principle or authority, was substituted in its place”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 20. raw contradiction · shown no · cos 0.93
- A (Crisis ¶474): To know who she shall regard or dislike, she asks what country they are of, what religion they profess, and what property they enjoy.
- B (Crisis ¶297): We inquire not into the rank of the offenders, nor into their religious persuasion; we have no business with either, our part being only to find them out and exhibit them to justice.
- fields: relation opposite, words “what country they are of, what religion they profess, and what property they enjoy. vs. not into the rank of the offend­”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 21. raw contradiction · shown direct · cos 0.92
- A (Crisis ¶474): To know who she shall regard or dislike, she asks what country they are of, what religion they profess, and what property they enjoy.
- B (Crisis ¶163): Removed from the eye of that country that supports them, and distant from the government that employs them, they cut and carve for themselves, and there is none to call them to account.
- fields: relation opposite, words “country”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 22. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶539): We were returning with folded arms from the fatigues of war, and thinking and sitting leisurely down to enjoy repose.
- B (Crisis ¶207): But as the scenes of war are closed, and every man preparing for home and happier times, I therefore take my leave of the subject.
- fields: relation opposite, words “returning with folded arms from the fatigues of war, and thinking and sitting leisurely down to enjoy repose. But as the”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 23. raw contradiction · shown no · cos 0.97
- A (Age of Reason ¶777): It has been the most dishonourable belief against the character of the divinity, the most destructive to morality, and the peace and happiness of man, that ever was propagated since man began to exist.
- B (Age of Reason ¶234): In Middleton we see the manly eloquence of an enlarged mind, and the genuine sentiments of a true believer in his Creator.
- fields: relation opposite, words “most dishonourable belief against the character of the divinity, the most destructive to morality, and the peace and сча”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 24. raw contradiction · shown direct · cos 0.96
- A (Essays ¶433): The expense of that war was twenty-one millions and an half.
- B (Essays ¶434): The expense of the preceding war was thirty-two millions and a quarter; for the sake of even numbers, say, thirty-two millions; the half of which (sixteen) makes forty-eight millions for the expense of that war.
- fields: relation opposite, words “twenty-one millions and an half. vs thirty-two millions and a quarter; for the sake of even numbers, say, thirty-two;...”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 25. raw contradiction · shown no · cos 0.93
- A (Essays ¶433): The expense of that war was twenty-one millions and an half.
- B (Essays ¶457): The quantity therefore in England cannot be more than sixteen millions, which is four millions less than the amount of the taxes.
- fields: relation opposite, words “twenty-one millions and an half”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 26. raw contradiction · shown no · cos 0.95
- A (Crisis ¶626): They differ in every circumstance from men in the field, and leave no pretence for severity of punishment.
- B (Crisis ¶335): Men who are sincere in defending their freedom, will always feel concern at every circumstance which seems to make against them; it is the natural and honest consequence of all affectionate attachments, and the want of it is a vice.
- fields: relation opposite, words “differ in every circumstance from men in the field, and leave no pretence for severity of punishment.”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 27. raw contradiction · shown no · cos 0.95
- A (Crisis ¶626): They differ in every circumstance from men in the field, and leave no pretence for severity of punishment.
- B (Crisis ¶47): Success and power are the only situations in which clemency can be shown, and those who are cruel, because they are victorious, can with the same facility act any other degenerate character.
- fields: relation opposite, words “differ in every circumstance from men in the field, and leave no pretence for severity of punishment. vs Success and all”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 28. raw contradiction · shown direct · cos 0.96
- A (Essays ¶131): It is more than probable that their first laws will have the title only of Regulations, and be enforced by no other penalty than public disesteem.
- B (Essays ¶363): But, exclusive of the right which any generation has to act collectively as a testator, the objects to which it applies itself in this case, are not within the compass of any law, or of any will or testament.
- fields: relation opposite, words “not within the compass of any law, or of any will or testament”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 29. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶454): Characters like these are to be found in every country, and every country will despise them.
- B (Crisis ¶336): It is distressing to see an enemy advancing into a country, but it is the only place in which we can beat them, and in which we have always beaten them, whenever they made the attempt.
- fields: relation opposite, words “every country, and every country will despise them. vs. It is distressing to see an enemy advancing into a country, but”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 30. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶627): It rests with you to prevent the sufferings of both.
- B (Essays ¶170): Wherefore instead of making for peace, it makes against it, and destroys the very foundation it seems to stand on.
- fields: relation opposite, words “instead of making for peace, it makes against it, and destroys the very foundation it seems to stand on.”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 31. raw contradiction · shown direct · cos 0.93
- A (Crisis ¶216): You informed the conferees that you were two months in soliciting these powers.
- B (Crisis ¶215): Your friends, the Tories, announced your coming, with high descriptions of your unlimited powers; but your proclamation has given them the lie, by showing you to be a commissioner without authority.
- fields: relation opposite, words “unlimited powers; but your proclamation has given them the lie, by showing you to be a commissioner without authority.”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 32. raw contradiction · shown direct · cos 0.95
- A (Essays ¶457): The quantity therefore in England cannot be more than sixteen millions, which is four millions less than the amount of the taxes.
- B (Essays ¶434): The expense of the preceding war was thirty-two millions and a quarter; for the sake of even numbers, say, thirty-two millions; the half of which (sixteen) makes forty-eight millions for the expense of that war.
- fields: relation opposite, words “cannot be more than sixteen millions, which is four millions less than the amount of the taxes. vs. thirty-two millions;”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 33. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶416): Here are Whigs that will make you welcome, and enemies that dread your coming.
- B (Crisis ¶219): Recommend them, for consolation, to your master’s court; there perhaps they may make a shift to live on the scraps of some dangling parasite, and choose companions among thousands like themselves.
- fields: relation opposite, words “welcome, and enemies that dread your coming. vs. there perhaps they may make a shift to live on the scraps of some dangl”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 34. raw contradiction · shown no · cos 0.94
- A (Crisis ¶416): Here are Whigs that will make you welcome, and enemies that dread your coming.
- B (Crisis ¶412): Here are others skulking in secret, many making a market of the times, and numbers who are changing to Whig or Tory with the circumstances of every day.
- fields: relation opposite, words “welcome, and enemies that dread your coming. vs skulking in secret, many making a market of the times, and numbers who”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 35. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶486): The crown would have said that it conquered for itself, and that to conquer for Parliament was an unknown case.
- B (Crisis ¶149): But if independence was to be granted, if Parliament deemed that measure prudent, he foresaw, in his own mind, that England was undone.
- fields: relation opposite, words “conquered for itself, and that to conquer for Parliament was an unknown case. But if independence was to be granted, if”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 36. raw contradiction · shown direct · cos 0.93
- A (Crisis ¶203): Our citizenship in any particular state is only our local distinction.
- B (Essays ¶315): It resides essentially in the whole people, and every citizen has an equal right to unite in its exercise.
- fields: relation opposite, words “only our local distinction. It resides essentially in the whole people”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 37. raw contradiction · shown direct · cos 0.93
- A (Crisis ¶203): Our citizenship in any particular state is only our local distinction.
- B (Essays ¶7): Every individual in the world is born therein with legitimate claims on a certain kind of property, or its equivalent.
- fields: relation opposite, words “Our citizenship in any particular state is only our local distinction. Every individual in the world is born therein”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 38. raw contradiction · shown no · cos 0.95
- A (Crisis ¶383): Never did a nation invite destruction upon itself with the eagerness and the ignorance with which Britain has done.
- B (Crisis ¶32): She has risen into greatness without the knowledge and against the will of England, and has a right to the unmolested enjoyment of her own created wealth.
- fields: relation opposite, words “Britain has done”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 39. raw contradiction · shown direct · cos 0.93
- A (Crisis ¶397): A few moments, well applied, may yet preserve her from political destruction.
- B (Crisis ¶171): But for England to receive anything from America now, after so many insults, injuries and outrages, acted towards us, would show such a spirit of meanness in her, that we could not but despise her for accepting it.
- fields: relation opposite, words “But for England to receive anything from America now, after so many insults, injuries and outrages, acted towards us,”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 40. raw contradiction · shown direct · cos 0.93
- A (Crisis ¶397): A few moments, well applied, may yet preserve her from political destruction.
- B (Crisis ¶449): Little did I think, at this period of the war, to see a proclamation which could promise you no one useful purpose whatever, and tend only to expose you.
- fields: relation opposite, words “preserve her from political destruction. ... promise you no one useful purpose whatever, and tend only to expose you.”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 41. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶585): There is not money enough, and, what is equally as true, the people will not let there be money enough.
- B (Crisis ¶103): And as this fund will make our system of finance complete, and is strictly just, and consequently requires nothing but honesty to do it, there needs but little to be said upon it.
- fields: relation opposite, words “not money enough, and, what is equally as true, the people will not let there be money enough. vs. this fund will make”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 42. raw contradiction · shown no · cos 0.96
- A (Crisis ¶140): It goes on the supposition that the public are not honest men, and that they may be managed by contrivance, though they cannot be conquered by arms.
- B (Essays ¶217): No man can assign the least pretence for his fears, on any other grounds, than such as are truly childish and ridiculous, viz. that one colony will be striving for superiority over another.
- fields: relation opposite, words “It goes on the supposition that the public are not honest men, and that they may be managed by contrivance, though they”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 43. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶162): And I, who know both countries, know well, that the people of America can afford to pay their share of the expense much better than the people of England can.
- B (Crisis ¶93): It has been our error, as well as our misfortune, to blend the affairs of each state, especially in money matters, with those of the United States; whereas it is our case, convenience and interest, to keep them separate.
- fields: relation opposite, words “blend the affairs of each state, especially in money matters, with those of the United States; whereas it is our case,  ”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 44. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶162): And I, who know both countries, know well, that the people of America can afford to pay their share of the expense much better than the people of England can.
- B (Crisis ¶438): You ought to know, gentlemen, that England and Scotland, are far more exposed to incendiary desolation than America, in her present state, can possibly be.
- fields: relation opposite, words “can afford to pay their share of the expense much better than... far more exposed to incendiary desolation than America,”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 45. raw contradiction · shown direct · cos 0.96
- A (Essays ¶60): A plan upon this principle would benefit the revolution by the energy that springs from the consciousness of justice.
- B (Crisis ¶473): It is a substitute for a principle that is wanting and ever will be wanting till the idea of national honor be rightly understood.
- fields: relation opposite, words “principle”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 46. raw contradiction · shown direct · cos 0.93
- A (Essays ¶345): During the minority of minors their rights are under the sacred guardianship of the aged.
- B (Essays ¶318): All citizens are bound to unite in this guarantee, and in enforcing the law when summoned in its name.
- fields: relation opposite, words “minority of minors their rights are under the sacred guardianship of the aged. All citizens are bound to unite in this”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 47. raw contradiction · shown direct · cos 0.95
- A (Essays ¶13): Intriguing candidates will go about among those who have not the means to pay the direct tax and pay it for them, on condition of receiving their votes.
- B (Essays ¶77): It is both reasonable and generous to suppose, that persons not under immediate necessity, will suspend their right of drawing on the fund, until it acquire, as it will do, a greater degree of ability.
- fields: relation opposite, words “those who have not the means to pay the direct tax and pay it for them, on condition of receiving their votes. vs. until”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 48. raw contradiction · shown direct · cos 0.97
- A (Crisis ¶362): It was intended to have withdrawn the garrison from Fort Washington after it had answered the former of those purposes, but the fate of that day put a prize into your hands without much honor to yourselves.
- B (Crisis ¶215): Your friends, the Tories, announced your coming, with high descriptions of your unlimited powers; but your proclamation has given them the lie, by showing you to be a commissioner without authority.
- fields: relation opposite, words “your coming, with high descriptions of your unlimited powers; but your proclamation has given them the lie, by showing”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 49. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶174): As America is gone, the only act of manhood is to let her go.
- B (Crisis ¶451): That time is past and she in her turn is petitioning our acceptance.
- fields: relation opposite, words “let her go. That time is past and she in her turn is petitioning our acceptance.”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 50. raw contradiction · shown no · cos 0.97
- A (Crisis ¶642): But the ground of security which Lord Sheffield has chosen to erect his policy upon, is of a nature which ought, and I think must, awaken in every American a just and strong sense of national dignity.
- B (Crisis ¶180): The management of Lord Shelburne, whatever may be his views, is a caution to us, and must be to the world, never to regard British assurances.
- fields: relation opposite, words “ground of security... ought... awaken in every American a just and strong sense of national dignity”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 51. raw contradiction · shown direct · cos 0.95
- A (Age of Reason ¶463): It appears from these books, that the whole time of his being a preacher was not more than eighteen months; and it was only during this short time that those men became acquainted with him.
- B (Age of Reason ¶675): It came to pass, however, as the story relates, that the Ninevites reformed, and that God, according to the Bible phrase, repented him of the evil he had said he would do unto them, and did it not.
- fields: relation opposite, words “not more than eighteen months; and it was only during this short time that those men became acquainted with him. vs. the”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 52. raw contradiction · shown no · cos 0.95
- A (Age of Reason ¶463): It appears from these books, that the whole time of his being a preacher was not more than eighteen months; and it was only during this short time that those men became acquainted with him.
- B (Age of Reason ¶258): It has been my intention, for several years past, to publish my thoughts upon religion; I am well aware of the difficulties that attend the subject, and from that consideration, had reserved it to a more advanced period of life.
- fields: relation opposite, words “the whole time of his being a preacher was not more than eighteen months”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 53. raw contradiction · shown direct · cos 0.96
- A (Age of Reason ¶258): It has been my intention, for several years past, to publish my thoughts upon religion; I am well aware of the difficulties that attend the subject, and from that consideration, had reserved it to a more advanced period of life.
- B (Age of Reason ¶38): Of these it is scarcely worth while to waste time, ink, and paper upon; I shall, therefore, confine myself chiefly to those referred to in the aforesaid four books of the New Testament.
- fields: relation opposite, words “publish my thoughts upon religion; I shall, therefore, confine myself chiefly to those referred to in the aforesaid four”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 54. raw contradiction · shown no · cos 0.96
- A (Essays ¶456): I have said in the foregoing paragraph that there is not gold and silver enough in the nation to pay the taxes in coin, and consequently that there cannot be enough in the bank to pay the notes.
- B (Essays ¶487): No place remained open wherein to crowd an additional quantity of bank notes but among the class of people I have just mentioned, and the means of doing this could be best effected by coining five-pound notes.
- fields: relation opposite, words “not gold and silver enough in the nation to pay the taxes in coin, and consequently that there cannot be enough in the”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 55. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶473): In private life we call it by the plain name of bullying, and the elevation of rank cannot alter its character.
- B (Crisis ¶447): The expression is an unmeaning barbarism, and wholly unphilosophical, when applied to beings of the same species, let their station in the creation be what it may.
- fields: relation opposite, words “call it by the plain name of bullying, and the elevation of rank cannot alter its character. vs. The expression is an un”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 56. raw contradiction · shown direct · cos 0.92
- A (Essays ¶32): Cultivation is at least one of the greatest natural improvements ever made by human invention.
- B (Crisis ¶389): But in this country the aggravation is heightened by a new combination of affecting circumstances.
- fields: relation opposite, words “aggravation is heightened by a new combination of affecting circumstances”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 57. raw contradiction · shown direct · cos 0.92
- A (Essays ¶32): Cultivation is at least one of the greatest natural improvements ever made by human invention.
- B (Essays ¶23): On the other hand, the natural state is without those advantages which flow from agriculture, arts, science, and manufactures.
- fields: relation opposite, words “the natural state is without those advantages which flow from agriculture, arts, science, and manufactures.”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 58. raw contradiction · shown direct · cos 0.95
- A (Essays ¶389): If it be asked how they could have been acquired, no answer but that of robbery can be given.
- B (Age of Reason ¶298): But could he gain a knowledge of that agency, so as to be able to apply it in practice, we might then say that another canonical book of the word of God had been discovered.
- fields: relation opposite, words “no answer but that of robbery can be given. But could he gain a knowledge of that agency, so as to be able to apply it”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 59. raw contradiction · shown direct · cos 0.96
- A (Crisis ¶283): From every circumstance it is evident, that it was the determination of the British court to have nothing to do with America but to conquer her fully and absolutely.
- B (Essays ¶183): But even this is admitting more than is true, for I answer roundly, that America would have flourished as much, and probably much more, had no European power had anything to do with her.
- fields: relation opposite, words “to have nothing to do with America but to conquer her fully and absolutely. ... had no European power had anything to do”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 60. raw contradiction · shown no · cos 0.96
- A (Age of Reason ¶486): Man frequently fails in accomplishing his end, from a natural inability of the power to the purpose; and frequently from the want of wisdom to apply power properly.
- B (Age of Reason ¶792): As an engine of power, it serves the purpose of despotism; and as a means of wealth, the avarice of priests; but so far as respects the good of man in general, it leads to nothing here or hereafter.
- fields: relation opposite, words “fails in accomplishing his end, from a natural inability of the power to the purpose; and frequently from the want of”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 61. raw contradiction · shown no · cos 0.94
- A (Essays ¶294): Every citizen shall be free in the exercise of his religion (culte).
- B (Essays ¶363): But, exclusive of the right which any generation has to act collectively as a testator, the objects to which it applies itself in this case, are not within the compass of any law, or of any will or testament.
- fields: relation opposite, words “exclusive of the right which any generation has to act collectively as a testator, the objects to which it applies in”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 62. raw contradiction · shown direct · cos 0.94
- A (Crisis ¶479): They know no other influence than corruption and reckon all their probabilities from precedent.
- B (Crisis ¶221): The circle of them is not so great as some imagine; the influence of a few have tainted many who are not naturally corrupt.
- fields: relation opposite, words “know no other influence than corruption and reckon all their probabilities from precedent. vs. influence of a few have”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 63. raw contradiction · shown direct · cos 0.93
- A (Crisis ¶479): They know no other influence than corruption and reckon all their probabilities from precedent.
- B (Crisis ¶407): They have no idea of a people submitting even to temporary inconvenience from an attachment to rights and privileges.
- fields: relation opposite, words “know no other influence than corruption and reckon all their probabilities from precedent. They have no idea of a people”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 64. raw contradiction · shown direct · cos 0.96
- A (Crisis ¶390): The vision of pleasurable delusion is wearing away, and changing to the barren wild of age and sorrow.
- B (Crisis ¶384): But it is the wish and the declaration of a man whom anguish and disappointment have driven to despair, and who is daily decaying into the grave with constitutional rottenness.
- fields: relation opposite, words “wearing away, and changing to the barren wild of age and sorrow. But it is the wish and the declaration of a man whom”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 65. raw contradiction · shown direct · cos 0.95
- A (Crisis ¶390): The vision of pleasurable delusion is wearing away, and changing to the barren wild of age and sorrow.
- B (Crisis ¶304): The free spirit on which the American cause is founded, disdains to mix with such an impurity, and leaves it as rubbish fit only for narrow and suspicious minds to grovel in.
- fields: relation opposite, words “wearing away, and changing to the barren wild of age and sorrow. vs. disdains to mix with such an impurity, and leaves”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 66. raw contradiction · shown direct · cos 0.96
- A (Crisis ¶546): America, rich in patriotism and produce, can want neither men nor supplies, when a serious necessity calls them forth.
- B (Essays ¶191): But this is mere presumption; the fate of war is uncertain, neither do the expressions mean anything; for this continent would never suffer itself to be drained of inhabitants, to support the British arms in either Asia, Africa, or Europe.
- fields: relation opposite, words “neither do the expressions mean anything; for this continent would never suffer itself to be drained of inhabitants, to”, same_subject , own yes, both true ; subjects:  / 
- label: **false** (not a contradiction: different subjects, or one does not deny the other)

### 67. raw contradiction · shown no · cos 0.96
- A (Age of Reason ¶556): It is, however, one of the best books in the Bible, for it is free from murder and rapine.
- B (Age of Reason ¶746): The reader will see by those extracts that the authenticity of the books of the New Testament was denied, and the books treated as tales, forgeries, and lies, at the time they were voted to be the word of God.
- fields: relation opposite, words “one of the best books in the Bible, for it is free from murder and rapine. vs. authenticity of the books of the Newestam”, same_subject , own yes, both true ; subjects:  / 
- label: 

### 68. raw contradiction · shown no · cos 0.96
- A (Age of Reason ¶556): It is, however, one of the best books in the Bible, for it is free from murder and rapine.
- B (Age of Reason ¶167): If so, it is another instance of the disordered state of the Bible, and corroborates what I have said with respect to the name and description of Cyrus being in the book of Isaiah, to which it cannot chronologically belong.
- fields: relation opposite, words “one of the best books in the Bible, for it is free from murder and rapine. If so, it is another instance of the ordered/”, same_subject , own yes, both true ; subjects:  / 
- label: 


**447 pairs: raw contradiction verdicts 68, shown after the rule 42, invalid 29.** 1207 s.
