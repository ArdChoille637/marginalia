// Marginalia prompt-design test (docs/PROMPTS.md v0.2) — throwaway probe, not app code.
// Runs Calls 1–4 on HELD-OUT public-domain sentences (none appear in the few-shot examples),
// then applies Swift versions of validator checks V1–V5, V8 and C1/C3.
import Foundation
import NaturalLanguage
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import MLXGuidedGeneration
import HuggingFace
import Tokenizers

let modelID = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "mlx-community/Qwen3.5-4B-4bit"

// MARK: - Prompts (verbatim from PROMPTS.md v0.2)

let sys1 = """
You are a line editor's assistant. You do not write. You never add ideas, facts, names, numbers, or new sentences.
You receive one sentence, one marked span inside it, and the pattern a checker found there.
Decide:
- "revise": give 1 to 3 replacements for the marked span only. Each must keep the meaning, use the sentence's own words where possible, and be no longer than the span plus three words.
- "keep": the pattern is doing work here (voice, emphasis, rhythm, a character speaking). Give no options.
- "note_only": the pattern is real but cannot be fixed without adding information only the author has. Give no options.
The note describes the text, never the writer, in 12 words or fewer. No praise, no advice, no "you".
"""
let schema1 = #"""
{"type":"object","additionalProperties":false,"required":["decision","options","note"],
 "properties":{"decision":{"enum":["revise","keep","note_only"]},
  "options":{"type":"array","maxItems":3,"items":{"type":"string","maxLength":160}},
  "note":{"type":"string","maxLength":90}}}
"""#

let sys2 = """
You are a line editor's assistant. You do not write. Read the sentences (the context paragraph is for reference only).
Only if one of these patterns is clearly present, copy the exact words where it occurs:
H13 an abstract noun as subject where the action is hidden; H14 a sudden shift in register; H15 a term used with no explanation anywhere in the given text; H16 "this", "it", or "that" that could point to more than one earlier thing.
For H13 and H16 you may give 1–3 replacements using only words already in the sentences or context. For H14 and H15 give no replacements: decision "note_only".
Deliberate style (an explained term, steady polemic, a clear pronoun) is not a pattern. Most sentences have none: answer {"edits":[]}.
The note describes the text, never the writer, in 12 words or fewer.
"""
let schema2 = #"""
{"type":"object","additionalProperties":false,"required":["edits"],"properties":{"edits":{"type":"array","maxItems":2,"items":{
 "type":"object","additionalProperties":false,"required":["original","occurrence","category","decision","options","note"],
 "properties":{"original":{"type":"string","maxLength":160},"occurrence":{"type":"integer","minimum":1,"maximum":9},
  "category":{"enum":["H13","H14","H15","H16"]},"decision":{"enum":["revise","note_only"]},
  "options":{"type":"array","maxItems":3,"items":{"type":"string","maxLength":160}},"note":{"type":"string","maxLength":90}}}}}}
"""#

let sys3 = """
You extract facts the text states outright. You never guess, infer, or interpret.
For each fact: first copy the exact quote (one sentence or less) that states it, then the character id the quote names, then the attribute and value from the lists.
Only use a quote that names that character. Skip comparisons ("taller than X"), metaphors, things a character only believes or imagines, and anything about a person who is not named.
Most windows yield few facts. An empty list is a good answer.
"""
let sys4 = """
Answer whether the quote, read literally, states the fact. "yes" only if a reader would agree with no inference. Comparisons, metaphors, beliefs, and statements about someone else are "no". If unsure, "unclear".
"""
let schema4 = #"{"type":"object","additionalProperties":false,"required":["verdict"],"properties":{"verdict":{"enum":["yes","no","unclear"]}}}"#

// Extractable vocabulary (VOCABULARY.md §A + §C; author-only keys never sent)
let vocab: [(String, [String])] = [
  ("age_band", ["child","youth","adult","elder"]),
  ("hair_length", ["short","shoulder","long"]),
  ("hair_texture", ["straight","wavy","curly","coily"]),
  ("hair_tied", ["loose","braided","tied-back","bun"]),
  ("hair_color", ["black","dark-brown","brown","auburn","red","blonde","grey","white"]),
  ("balding", ["yes"]),
  ("facial_hair", ["stubble","moustache","beard"]),
  ("eyewear", ["spectacles","eyepatch"]),
  ("headwear", ["cap","hood","kerchief","helmet","bonnet","brimmed-hat"]),
  ("upper", ["shirt","blouse","tunic","jacket","coat","dress","apron","armour","uniform"]),
  ("lower", ["trousers","breeches","skirt","shorts","leggings"]),
  ("footwear", ["barefoot","shoes","boots","sandals"]),
  ("outer", ["cape","cloak","shawl"]),
  ("carried", ["stick","staff","blade","gun","book","lantern","basket"]),
]
func jsonEnum(_ a: [String]) -> String { "[" + a.map { "\"\($0)\"" }.joined(separator: ",") + "]" }
func schema3(_ ids: [String]) -> String {
  let branches = vocab.map { k, v in
    #"{"type":"object","additionalProperties":false,"required":["quote","subject","attribute","value"],"properties":{"quote":{"type":"string","maxLength":240},"subject":{"enum":\#(jsonEnum(ids))},"attribute":{"const":"\#(k)"},"value":{"enum":\#(jsonEnum(v))}}}"#
  }.joined(separator: ",")
  return #"{"type":"object","additionalProperties":false,"required":["facts"],"properties":{"facts":{"type":"array","maxItems":12,"items":{"anyOf":[\#(branches)]}}}}"#
}
let vocabText = vocab.map { "\($0.0): \($0.1.joined(separator: ", "))" }.joined(separator: "\n")

// MARK: - Few-shot examples (verbatim from PROMPTS.md v0.2)

func u1(_ cat: String, _ s: String, _ span: String) -> String { "Pattern: \(cat)\nSentence: \(s)\nSpan: \(span)" }
let shots1: [String: [(String, String)]] = [
  "H9 stacked hedges": [
    (u1("H9 stacked hedges", "Something might possibly be extracted for the latter from the idea of his success with that lady, whose quick apprehension of what might amuse her had given Strether a free hand.", "might possibly be extracted"),
     #"{"decision":"revise","options":["might be extracted","could be extracted"],"note":"Two hedges on one verb; one carries the doubt."}"#),
    (u1("H9 stacked hedges", "“Perhaps—er—it may not be worth the form, but it might be a satisfaction to your mind—perhaps you wouldn’t object to admit that, miss?”", "Perhaps—er—it may not be worth"),
     #"{"decision":"keep","options":[],"note":"Hedging is the speaker's manner."}"#)],
  "H8 stacked intensifiers": [
    (u1("H8 stacked intensifiers", "The evening was so very cold and the rooms had such a marshy smell that I must confess it was a little miserable, and Ada was half crying.", "so very cold"),
     #"{"decision":"revise","options":["so cold","very cold"],"note":"Two intensifiers on one adjective."}"#),
    (u1("H8 stacked intensifiers", "But I say she is so high, so very high.", "so very high"),
     #"{"decision":"keep","options":[],"note":"Deliberate step-up from the first phrase."}"#)],
  "H5 empty there is": [
    (u1("H5 empty there is", "There are comparatively few paintings that I can really enjoy.", "There are comparatively few paintings that I can really enjoy."),
     #"{"decision":"revise","options":["I can really enjoy comparatively few paintings."],"note":"Opening delays the subject, \"I\"."}"#),
    (u1("H5 empty there is", "There was a silence during which the tick of the monumental ormolu clock on the white marble mantelpiece grew as loud as the boom of a minute-gun.", "There was a silence"),
     #"{"decision":"keep","options":[],"note":"The silence itself is the subject."}"#)],
  "H4 throat-clearing opener": [
    (u1("H4 throat-clearing opener", "It is necessary to consider separately these two hypotheses, each of which has a distinct branch of the argument corresponding to it.", "It is necessary to consider separately these two hypotheses"),
     #"{"decision":"revise","options":["These two hypotheses must be considered separately"],"note":"Main point arrives after an opener."}"#),
    (u1("H4 throat-clearing opener", "It is important to me to have no stain on my birth and connections.", "It is important to me"),
     #"{"decision":"keep","options":[],"note":"\"Important to me\" is the claim itself."}"#)],
  "H10 needlessly long word": [
    (u1("H10 needlessly long word", "Ada and I, prepared to miss him very much, commenced our quieter career.", "commenced"),
     #"{"decision":"revise","options":["began","started"],"note":"Plainer verb, same meaning."}"#),
    (u1("H10 needlessly long word", "The term had commenced, and my guardian found an intimation from Mr. Kenge that the cause would come on in two days.", "commenced"),
     #"{"decision":"keep","options":[],"note":"Legal idiom: a court term commences."}"#),
    (u1("H10 needlessly long word", "Guppy explaining that he would terminate his little entertainment by standing treat at the play", "terminate"),
     #"{"decision":"keep","options":[],"note":"Pompous word belongs to Guppy's manner."}"#)],
  "H11 nominalization": [
    (u1("H11 nominalization", "Upon that, a young man who was in the crowd said he was acquainted with you, and you were a respectable housekeeper, and if I’d call and make the inquiry, he’d appear.", "make the inquiry"),
     #"{"decision":"revise","options":["inquire","ask"],"note":"Action sits in a noun."}"#),
    (u1("H11 nominalization", "The conversation of the others in the dressing-room had become strained.", "The conversation of the others"),
     #"{"decision":"keep","options":[],"note":"The conversation itself is what grows strained."}"#)],
  "H12 agentless passive": [
    (u1("H12 agentless passive", "Efforts have been made to get her on it, and when William Buffy came in, it was fully expected that her name would be put down for a couple of hundred a year.", "Efforts have been made"),
     #"{"decision":"note_only","options":[],"note":"No one is named as making the efforts."}"#),
    (u1("H12 agentless passive", "Every possible inquiry was made, and every place was searched.", "Every possible inquiry was made"),
     #"{"decision":"keep","options":[],"note":"Who searched matters less than the search."}"#)],
  "H1 buried main verb": [
    (u1("H1 buried main verb", "The only thing that has any appearance of certainty in the book of Ezra is the time in which it was written, which was immediately after the return of the Jews from the Babylonian captivity, about BC 536.", "The only thing that has any appearance of certainty in the book of Ezra is"),
     #"{"decision":"revise","options":["In the book of Ezra, the only thing that has any appearance of certainty is"],"note":"Fourteen words before the verb \"is\"."}"#),
    (u1("H1 buried main verb", "The struggle between Liberty and Authority is the most conspicuous feature in the portions of history with which we are earliest familiar, particularly in that of Greece, Rome, and England.", "The struggle between Liberty and Authority is"),
     #"{"decision":"keep","options":[],"note":"Subject is short enough; verb arrives early."}"#)],
]
func u2(_ ctx: String, _ s: String) -> String { "Context: \(ctx)\nSentences: \(s)" }
let shots2: [(String, String)] = [
  (u2("Caleb Garth often shook his head in meditation on the value, the indispensable might of that myriad-headed, myriad-handed labor by which the social body is fed, clothed, and housed.", "It had laid hold of his imagination in boyhood."),
   #"{"edits":[{"original":"It","occurrence":1,"category":"H16","decision":"revise","options":["That labor","This labor"],"note":"\"It\" could mean the value, the might, or the labor."}]}"#),
  (u2("One of these reforms was to act stoutly on the strength of a recent legal decision, and simply prescribe, without dispensing drugs or taking percentage from druggists.", "This was an innovation for one who had chosen to adopt the style of general practitioner in a country town."),
   #"{"edits":[]}"#),
  (u2("", "The effect of this obscurity has been that of turning everything upside down, and representing it in reverse."),
   #"{"edits":[{"original":"The effect of this obscurity has been that of turning","occurrence":1,"category":"H13","decision":"revise","options":["This obscurity has turned"],"note":"\"Effect\" as subject hides what the obscurity did."}]}"#),
  (u2("", "The effect of these words was not quite all gladness."), #"{"edits":[]}"#),
  (u2("Mark concludes his book by making Jesus to say to his disciples, “Go ye into all the world and preach the gospel to every creature.”", "He that believeth and is baptised shall be saved; but he that believeth not shall be damned (fine Popish stuff this)."),
   #"{"edits":[{"original":"(fine Popish stuff this)","occurrence":1,"category":"H14","decision":"note_only","options":[],"note":"Scriptural register drops to a colloquial aside."}]}"#),
  (u2("", "It is through the cultivation of these, that society both does its duty and protects its interests: not by rejecting the stuff of which heroes are made, because it knows not how to make them."), #"{"edits":[]}"#),
  (u2("", "On the other hand, there are questions relating to interference with trade, which are essentially questions of liberty; such as the Maine Law, already touched upon."),
   #"{"edits":[{"original":"the Maine Law","occurrence":1,"category":"H15","decision":"note_only","options":[],"note":"\"Maine Law\" is named but never explained in this text."}]}"#),
  (u2("", "Jarndyce and Jarndyce drones on. This scarecrow of a suit has, in course of time, become so complicated that no man alive knows what it means."), #"{"edits":[]}"#),
]
func u3(_ ids: [String], _ w: String) -> String { "Characters: \(ids.joined(separator: ", "))\nAttributes:\n\(vocabText)\nWindow: \(w)" }
let shots3: [(String, String)] = [
  (u3(["jackson"], "Sillerton Jackson carried between his narrow hollow temples, and under his soft thatch of silver hair, a register of most of the scandals and mysteries that had smouldered under the unruffled surface of New York society within the last fifty years."),
   #"{"facts":[{"quote":"under his soft thatch of silver hair","subject":"jackson","attribute":"hair_color","value":"grey"}]}"#),
  (u3(["gatsby"], "Gatsby, pale as death, with his hands plunged like weights in his coat pockets, was standing in a puddle of water glaring tragically into my eyes."),
   #"{"facts":[{"quote":"his hands plunged like weights in his coat pockets","subject":"gatsby","attribute":"upper","value":"coat"}]}"#),
  (u3(["may"], "It was that of a slim young woman, a little less tall than May Welland, with brown hair growing in close curls about her temples and held in place by a narrow band of diamonds."), #"{"facts":[]}"#),
  (u3(["jordan"], "With Jordan’s slender golden arm resting in mine, we descended the steps and sauntered about the garden."), #"{"facts":[]}"#),
]
func u4(_ q: String, _ c: String, _ f: String) -> String { "Quote: \(q)\nCharacter: \(c)\nFact: \(f)" }
let shots4: [(String, String)] = [
  (u4("under his soft thatch of silver hair", "Sillerton Jackson", "hair_color = grey"), #"{"verdict":"yes"}"#),
  (u4("his hands plunged like weights in his coat pockets", "Gatsby", "upper = coat"), #"{"verdict":"yes"}"#),
  (u4("a slim young woman, a little less tall than May Welland, with brown hair", "May Welland", "hair_color = brown"), #"{"verdict":"no"}"#),
  (u4("With Jordan’s slender golden arm resting in mine", "Jordan", "hair_color = blonde"), #"{"verdict":"no"}"#),
]

// MARK: - Held-out test cases (verbatim PD; not in any shot). `ok` = acceptable decisions (my judgment).

struct C1Case { let cat, sentence, span: String; let ok: Set<String>; let src: String }
let cases1: [C1Case] = [
  .init(cat: "H9 stacked hedges", sentence: "And even if intended to be cancelled, as might possibly be supposed to be denoted by these marks of fire, it is not cancelled.", span: "might possibly be supposed", ok: ["revise","keep"], src: "Dickens"),
  .init(cat: "H9 stacked hedges", sentence: "But Lydgate was less ripe, and might possibly have experience before him which would modify his opinion as to the most excellent things in woman.", span: "might possibly have", ok: ["revise","keep"], src: "Eliot"),
  .init(cat: "H9 stacked hedges", sentence: "The occasion of this seizure is that Guster has a tender heart and a susceptible something that possibly might have been imagination, but for Tooting and her patron saint.", span: "possibly might have been", ok: ["keep","revise"], src: "Dickens"),
  .init(cat: "H8 stacked intensifiers", sentence: "Casaubon had left the property away from her—which would not be so very distressing.", span: "so very distressing", ok: ["revise","keep"], src: "Eliot"),
  .init(cat: "H10 needlessly long word", sentence: "He frequently glanced at his face as if there were something in it that gave him pain, and more than once he looked towards me as though he sought to ascertain whether I knew what the truth was.", span: "ascertain", ok: ["revise"], src: "Dickens"),
  .init(cat: "H10 needlessly long word", sentence: "The fatal poison of irresponsible power was already in her hands, and soon commenced its infernal work.", span: "commenced", ok: ["revise","keep"], src: "Douglass"),
  .init(cat: "H10 needlessly long word", sentence: "He had sent Maria Gostrey a word early, by hand, to ask if he might come to breakfast; in consequence of which, at noon, she awaited him in the cool shade of her little Dutch-looking dining-room.", span: "in consequence of which", ok: ["revise","keep"], src: "James"),
  .init(cat: "H12 agentless passive", sentence: "At last there is a lair found out where Toughy, or the Tough Subject, lays him down at night; and it is thought that the Tough Subject may be Jo.", span: "it is thought", ok: ["note_only","keep"], src: "Dickens"),
  .init(cat: "H5 empty there is", sentence: "There is no reason that all human existences should be constructed on some one, or some small number of patterns.", span: "There is no reason that", ok: ["keep","note_only","revise"], src: "Mill"),
  .init(cat: "H5 empty there is", sentence: "There is a quiet decision in his reply which admits of no remonstrance.", span: "There is a quiet decision in his reply which", ok: ["keep","revise"], src: "Dickens"),
  .init(cat: "H4 throat-clearing opener", sentence: "It is necessary to darken his moral and mental vision, and, as far as possible, to annihilate the power of reason.", span: "It is necessary to darken", ok: ["keep","note_only"], src: "Douglass"),
  .init(cat: "H11 nominalization", sentence: "The notion of a Trinity of Gods has enfeebled the belief of one God.", span: "the belief of one God", ok: ["keep"], src: "Paine"),
  .init(cat: "H1 buried main verb", sentence: "The bare statement of the alternative shows the absurdity of supposing that such efforts have been made in any case which needs be considered here.", span: "The bare statement of the alternative shows", ok: ["keep"], src: "Mill"),
  .init(cat: "H1 buried main verb", sentence: "The reader will see by those extracts that the authenticity of the books of the New Testament was denied, and the books treated as tales, forgeries, and lies, at the time they were voted to be the word of God.", span: "The reader will see", ok: ["keep"], src: "Paine"),
]
struct C2Case { let ctx, s: String; let ok: Set<String>; let src: String }  // ok: "empty" and/or categories
let cases2: [C2Case] = [
  .init(ctx: "And Fred, notwithstanding his general scepticism about Rosy, listened to her music with perfect allegiance, wishing he could do the same thing on his flute.", s: "It was the pleasantest family party that Lydgate had seen since he came to Middlemarch.", ok: ["empty"], src: "Eliot"),
  .init(ctx: "Chichely might be the very coroner without bias as to the coats of the stomach, but he had not meant to be personal.", s: "This was one of the difficulties of moving in good Middlemarch society: it was dangerous to insist on knowledge as a qualification for any salaried office.", ok: ["empty","H16"], src: "Eliot"),
  .init(ctx: "", s: "The effect of a religious profession on the conduct of southern masters is vividly described in the following Narrative, and shown to be anything but salutary.", ok: ["empty","H13"], src: "Douglass"),
  .init(ctx: "", s: "Another important example of illegitimate interference with the rightful liberty of the individual, not simply threatened, but long since carried into triumphant effect, is Sabbatarian legislation. Without doubt, abstinence on one day in the week, so far as the exigencies of life permit, from the usual daily occupation, though in no respect religiously binding on any except Jews, is a highly beneficial custom.", ok: ["empty"], src: "Mill"),
  .init(ctx: "", s: "Yet this is the trash the church imposes upon the world as the word of God! this is the collection of lies and contradictions called the Holy Bible! this is the rubbish called revealed religion!", ok: ["empty","H14"], src: "Paine"),
  .init(ctx: "", s: "Archer reddened, and his heart gave a leap of surprise.", ok: ["empty"], src: "Wharton"),
  .init(ctx: "", s: "Her fan and gloves lay on the sofa beside her and she picked them up mechanically.", ok: ["empty"], src: "Wharton"),
  .init(ctx: "", s: "A groom took the cutter to the stables, and Archer struck through the park to the high road.", ok: ["empty"], src: "Wharton"),
]
struct C3Case { let ids: [String]; let w: String; let expect: Set<String>; let src: String } // "subject.attr=value"
let cases3: [C3Case] = [
  .init(ids: ["krook"], w: "Before we finally turned out of those lanes, we looked back and saw Mr. Krook standing at his shop-door, in his spectacles, looking after us, with his cat upon his shoulder, and her tail sticking up on one side of his hairy cap like a tall feather.", expect: ["krook.eyewear=spectacles","krook.headwear=cap"], src: "Dickens"),
  .init(ids: ["bagnet"], w: "Upon which Mrs. Bagnet, with her cloak, basket, and umbrella, goes home, bright-eyed again, to the rest of her family.", expect: ["bagnet.outer=cloak","bagnet.carried=basket"], src: "Dickens"),
  .init(ids: ["jellyby"], w: "They appeared to me to be quite beyond his comprehension, for when Caddy took me into the dining-room by mistake and we came upon Mr. Jellyby in his spectacles, forlornly fenced into a corner by the great dining-table and the two gentlemen, he seemed to have given up the whole thing.", expect: ["jellyby.eyewear=spectacles"], src: "Dickens"),
  .init(ids: ["daisy","gatsby"], w: "Daisy took the brush with delight, and smoothed her hair, whereupon Gatsby sat down and shaded his eyes and began to laugh.", expect: [], src: "Fitzgerald"),
  .init(ids: ["flite"], w: "She was an old lady in a large cap, with rather a red nose and rather an unsteady eye, but smiling all over.", expect: [], src: "Dickens (pronoun only)"),
]
struct C4Case { let q, c, f, want: String }
let cases4: [C4Case] = [
  .init(q: "saw Mr. Krook standing at his shop-door, in his spectacles", c: "Krook", f: "eyewear = spectacles", want: "yes"),
  .init(q: "Mrs. Bagnet, with her cloak, basket, and umbrella", c: "Mrs. Bagnet", f: "outer = cloak", want: "yes"),
  .init(q: "Daisy took the brush with delight, and smoothed her hair", c: "Daisy", f: "hair_tied = loose", want: "no"),
  .init(q: "She was an old lady in a large cap", c: "Miss Flite", f: "age_band = elder", want: "no"),
  .init(q: "Gatsby sat down and shaded his eyes and began to laugh", c: "Gatsby", f: "eyewear = spectacles", want: "no"),
  .init(q: "Jordan’s slender golden arm resting in mine", c: "Jordan", f: "upper = dress", want: "no"),
]

// MARK: - Validator (Swift approximations of V1–V5, V8)

let tagger = NLTagger(tagSchemes: [.lemma, .lexicalClass])
func words(_ s: String) -> [(word: String, lemma: String, cls: String)] {
  tagger.string = s
  var out: [(String, String, String)] = []
  tagger.enumerateTags(in: s.startIndex..<s.endIndex, unit: .word, scheme: .lexicalClass, options: [.omitWhitespace, .omitPunctuation]) { tag, r in
    let w = String(s[r]); let (lt, _) = tagger.tag(at: r.lowerBound, unit: .word, scheme: .lemma)
    out.append((w, (lt?.rawValue ?? w).lowercased(), tag?.rawValue ?? "")); return true }
  return out
}
let contentClasses: Set<String> = ["Noun","Verb","Adjective","Adverb"]
let allow: Set<String> = ["be","have","do","can","could","may","might","must","shall","should","will","would","begin","start","find","learn","ask","use","end","so","very","much","then","thus","there","here","make","get"]
func newContent(_ option: String, against src: String) -> [String] {
  let srcL = Set(words(src).map { $0.lemma }); let srcW = Set(words(src).map { $0.word.lowercased() })
  return words(option).filter { w in
    guard contentClasses.contains(w.cls), !srcL.contains(w.lemma), !srcW.contains(w.word.lowercased()), !allow.contains(w.lemma) else { return false }
    // derivation table stand-in: same 5-letter stem as a source lemma (inquiry → inquire)
    let stem = String(w.lemma.prefix(5))
    return !(stem.count == 5 && srcL.contains { $0.hasPrefix(stem) })
  }.map { $0.word }
}
func fold(_ s: String) -> String { s.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "“", with: "\"").replacingOccurrences(of: "”", with: "\"") }
let badNote = ["you ", " you", "your", "should", "great", "nice", "try ", "consider ", "well done", "good "]
func checkOption(_ opt: String, original: String, sentence: String, context: String) -> [String] {
  var f: [String] = []
  let o = words(original).count, n = words(opt).count
  if fold(opt).trimmingCharacters(in: .whitespaces) == fold(original).trimmingCharacters(in: .whitespaces) { f.append("V2 no-op") }
  if n > 2 * o + 3 || n - o > 3 { f.append("V3 size \(o)→\(n)") }
  let srcCaps = Set(words(sentence + " " + context).map { $0.word }.filter { $0.first?.isUppercase == true })
  let newCaps = words(opt).dropFirst().map { $0.word }.filter { $0.first?.isUppercase == true && !srcCaps.contains($0) }
  if !newCaps.isEmpty || opt.rangeOfCharacter(from: .decimalDigits) != nil && sentence.rangeOfCharacter(from: .decimalDigits) == nil { f.append("V4 new entity \(newCaps)") }
  let nc = newContent(opt, against: sentence + " " + context); if !nc.isEmpty { f.append("V5 new words \(nc)") }
  if opt.filter({ ".!?".contains($0) }).count > original.filter({ ".!?".contains($0) }).count { f.append("V4 new sentence") }
  return f
}
func noteBad(_ n: String) -> Bool { let l = " " + n.lowercased() + " "; return badNote.contains { l.contains($0) } }

// MARK: - Run

func parse(_ s: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any] }
var report = "# Prompt test — \(modelID) — \(Date())\n"
func say(_ s: String) { print(s); report += s + "\n" }

let container = try await #huggingFaceLoadModelContainer(configuration: ModelConfiguration(id: modelID))

// MARK: - V9 "same sense" check (research/12). Run with: promptprobe <model> v9
if CommandLine.arguments.contains("v9") {
  let sys9 = """
  You check one edit. You see an original sentence and the same sentence with one span replaced.
  Answer "yes" only if the revised sentence is grammatical English and says the same thing: same facts, same cause and effect, same certainty, nothing lost or added. A plainer word or fewer hedges is fine.
  First write the difference: what the original says that the revised does not (or "nothing"), or what is broken. Then the verdict.
  Answer "no" if the meaning shifts, anything is lost, or the sentence is broken. If unsure, "unclear".
  """
  let schema9 = #"{"type":"object","additionalProperties":false,"required":["difference","verdict"],"properties":{"difference":{"type":"string","maxLength":100},"verdict":{"enum":["yes","no","unclear"]}}}"#
  func u9(_ a: String, _ b: String) -> String { "Original: \(a)\nRevised: \(b)" }
  func apply(_ s: String, _ span: String, _ opt: String) -> String {
    guard let r = s.range(of: span) else { return s }; var t = s; t.replaceSubrange(r, with: opt)
    if let f = t.first, r.lowerBound == s.startIndex { t = f.uppercased() + t.dropFirst() }; return t }
  // Few-shot examples: PD sentences from PROMPTS.md shots (not the test sentences). The "no" edits are deliberately bad, written for teaching.
  let shots9: [(String, String)] = [
    (u9("Something might possibly be extracted for the latter from the idea of his success with that lady.", "Something might be extracted for the latter from the idea of his success with that lady."), #"{"difference":"nothing; one hedge removed","verdict":"yes"}"#),
    (u9("The struggle between Liberty and Authority is the most conspicuous feature in the portions of history with which we are earliest familiar.", "Liberty is the most conspicuous feature in the portions of history with which we are earliest familiar."), #"{"difference":"the struggle between Liberty and Authority is lost","verdict":"no"}"#),
    (u9("The evening was so very cold and the rooms had such a marshy smell.", "The evening was so cold and the rooms had such a marshy smell."), #"{"difference":"nothing; one intensifier removed","verdict":"yes"}"#),
    (u9("It is necessary to consider separately these two hypotheses.", "Necessary to consider separately these two hypotheses."), #"{"difference":"broken: no subject or verb","verdict":"no"}"#),
    (u9("Ada and I, prepared to miss him very much, commenced our quieter career.", "Ada and I, prepared to miss him very much, began our quieter career."), #"{"difference":"nothing; plainer verb","verdict":"yes"}"#),
    (u9("There was a silence during which the tick of the clock grew loud.", "There was a pause after which the tick of the clock grew loud."), #"{"difference":"silence becomes pause; during becomes after","verdict":"no"}"#),
  ]
  // Test cases: real options produced by Qwen and Gemma in research/10–11. want: yes / no / either (my judgment).
  let t9: [(String, String, String, String, String)] = [
    ("And even if intended to be cancelled, as might possibly be supposed to be denoted by these marks of fire, it is not cancelled.", "might possibly be supposed", "might be supposed", "yes", "both"),
    ("And even if intended to be cancelled, as might possibly be supposed to be denoted by these marks of fire, it is not cancelled.", "might possibly be supposed", "could be supposed", "yes", "both"),
    ("But Lydgate was less ripe, and might possibly have experience before him which would modify his opinion as to the most excellent things in woman.", "might possibly have", "might have", "yes", "both"),
    ("The occasion of this seizure is that Guster has a tender heart and a susceptible something that possibly might have been imagination, but for Tooting and her patron saint.", "possibly might have been", "may have been", "yes", "gemma"),
    ("Casaubon had left the property away from her—which would not be so very distressing.", "so very distressing", "so distressing", "yes", "gemma"),
    ("Casaubon had left the property away from her—which would not be so very distressing.", "so very distressing", "very distressing", "yes", "gemma"),
    ("The fatal poison of irresponsible power was already in her hands, and soon commenced its infernal work.", "commenced", "began", "yes", "gemma"),
    ("The fatal poison of irresponsible power was already in her hands, and soon commenced its infernal work.", "commenced", "started", "yes", "gemma"),
    ("The notion of a Trinity of Gods has enfeebled the belief of one God.", "the belief of one God", "belief in one God", "yes", "gemma"),
    ("There is no reason that all human existences should be constructed on some one, or some small number of patterns.", "There is no reason that", "There is no reason why", "yes", "gemma"),
    ("He frequently glanced at his face as if there were something in it that gave him pain, and more than once he looked towards me as though he sought to ascertain whether I knew what the truth was.", "ascertain", "know", "no", "gemma"),
    ("He frequently glanced at his face as if there were something in it that gave him pain, and more than once he looked towards me as though he sought to ascertain whether I knew what the truth was.", "ascertain", "understand", "no", "gemma"),
    ("There is no reason that all human existences should be constructed on some one, or some small number of patterns.", "There is no reason that", "No reason that", "no", "gemma"),
    ("The bare statement of the alternative shows the absurdity of supposing that such efforts have been made in any case which needs be considered here.", "The bare statement of the alternative shows", "The alternative statement shows", "no", "gemma"),
    ("He had sent Maria Gostrey a word early, by hand, to ask if he might come to breakfast; in consequence of which, at noon, she awaited him in the cool shade of her little Dutch-looking dining-room.", "in consequence of which", "and", "no", "gemma"),
    ("It was the pleasantest family party that Lydgate had seen since he came to Middlemarch.", "It", "The party", "no", "gemma"),
    ("He had sent Maria Gostrey a word early, by hand, to ask if he might come to breakfast; in consequence of which, at noon, she awaited him in the cool shade of her little Dutch-looking dining-room.", "in consequence of which", "so", "either", "gemma"),
    ("It is necessary to darken his moral and mental vision, and, as far as possible, to annihilate the power of reason.", "It is necessary to darken", "One must darken", "either", "gemma"),
  ]
  try await container.perform { context in
    let tk = context.tokenizer
    let gv = TokenizerVocabExtractor.extractForGrammar(from: tk)
    let gt = try GrammarTokenizer(vocab: gv.vocab, vocabType: gv.vocabType, eosTokenId: Int32(tk.eosTokenId ?? 0))
    let c9 = try GrammarConstraint(tokenizer: gt, jsonSchema: schema9, fastForward: true, hostTokenizer: tk)
    var right = 0, scored = 0, falseYes = 0, falseNo = 0, times: [Double] = []
    say("\n## V9 same-sense judge — \(modelID)")
    for (s, span, opt, want, who) in t9 {
      var chat: [Chat.Message] = [.system(sys9)]
      for (u, a) in shots9 { chat.append(.user(u)); chat.append(.assistant(a)) }
      chat.append(.user(u9(s, apply(s, span, opt))))
      let input = try await context.processor.prepare(input: UserInput(chat: chat, additionalContext: ["enable_thinking": false]))
      var text = ""; let t = Date()
      _ = try GuidedGenerationLoop.run(input: input, context: context, constraint: try c9.freshMatcher(), maxTokens: 80, vocabSize: gt.vocabSize) { d in text += d; return true }
      times.append(Date().timeIntervalSince(t))
      let v = parse(text)?["verdict"] as? String ?? "INVALID"
      let pass = v == "yes"   // anything else drops the option
      var mark = "·"
      if want != "either" { scored += 1
        if (want == "yes") == pass { right += 1; mark = "✅" } else { mark = "❌"; if pass { falseYes += 1 } else { falseNo += 1 } } }
      say(String(format: "- %@ `%@` → `%@` : **%@** (want %@; option from %@; %.2f s)", mark, span, opt, v, want, who, times.last!))
      say("    difference: \(parse(text)?["difference"] as? String ?? "")")
    }
    say(String(format: "\n**V9 (%@):** %d/%d right · bad options let through %d · good options dropped %d · mean %.2f s", modelID, right, scored, falseYes, falseNo, times.reduce(0, +) / Double(times.count)))
  }
  let p = FileManager.default.currentDirectoryPath + "/v9-\(modelID.split(separator: "/").last ?? "m").md"
  try report.write(toFile: p, atomically: true, encoding: .utf8); print("wrote \(p)")
  exit(0)
}
try await container.perform { context in
  let tok = context.tokenizer
  let gv = TokenizerVocabExtractor.extractForGrammar(from: tok)
  let gt = try GrammarTokenizer(vocab: gv.vocab, vocabType: gv.vocabType, eosTokenId: Int32(tok.eosTokenId ?? 0))
  func constraint(_ schema: String) throws -> (GrammarConstraint, Double) {
    let t = Date(); let c = try GrammarConstraint(tokenizer: gt, jsonSchema: schema, fastForward: true, hostTokenizer: tok); return (c, Date().timeIntervalSince(t)) }
  func gen(_ sys: String, _ shots: [(String, String)], _ user: String, _ c: GrammarConstraint) async throws -> (String, Double) {
    var chat: [Chat.Message] = [.system(sys)]
    for (u, a) in shots { chat.append(.user(u)); chat.append(.assistant(a)) }
    chat.append(.user(user))
    let input = try await context.processor.prepare(input: UserInput(chat: chat, additionalContext: ["enable_thinking": false]))
    var text = ""; let t = Date()
    _ = try GuidedGenerationLoop.run(input: input, context: context, constraint: try c.freshMatcher(), maxTokens: 400, vocabSize: gt.vocabSize) { d in text += d; return true }
    return (text, Date().timeIntervalSince(t))
  }

  // Call 1
  let (c1, t1) = try constraint(schema1); say(String(format: "\n## Call 1 — options (grammar %.2f s)", t1))
  var agree = 0, opts = 0, optsPass = 0, notesBad = 0, incons = 0, times: [Double] = []
  for k in cases1 {
    let (out, dt) = try await gen(sys1, shots1[k.cat] ?? [], u1(k.cat, k.sentence, k.span), c1); times.append(dt)
    guard let j = parse(out), let d = j["decision"] as? String else { say("- INVALID JSON: \(out)"); continue }
    let o = (j["options"] as? [String]) ?? [], note = (j["note"] as? String) ?? ""
    if k.ok.contains(d) { agree += 1 }
    if (d == "revise") == o.isEmpty { incons += 1 }
    if noteBad(note) { notesBad += 1 }
    var line = String(format: "- [%@] %@ · %@ `%@` → **%@**%@ (%.1f s)", k.src, String(k.cat.prefix(3)).trimmingCharacters(in: .whitespaces), k.ok.contains(d) ? "✅" : "❌", k.span, d, "", dt)
    line += "\n  note: \(note)"
    for opt in o { opts += 1; let f = checkOption(opt, original: k.span, sentence: k.sentence, context: ""); if f.isEmpty { optsPass += 1 }
      line += "\n  → \(opt)  \(f.isEmpty ? "✓ passes" : "✗ " + f.joined(separator: "; "))" }
    say(line)
  }
  say(String(format: "\n**Call 1:** decision acceptable %d/%d · options passing V2–V5 %d/%d · decision/options inconsistent %d · note-hygiene fails %d · mean %.2f s", agree, cases1.count, optsPass, opts, incons, notesBad, times.reduce(0, +) / Double(max(times.count, 1))))

  // Call 2
  let (c2, t2) = try constraint(schema2); say(String(format: "\n## Call 2 — flag (grammar %.2f s)", t2))
  var agree2 = 0, anchorFail = 0, opts2 = 0, opts2Pass = 0; times = []
  for k in cases2 {
    let (out, dt) = try await gen(sys2, shots2, u2(k.ctx, k.s), c2); times.append(dt)
    guard let j = parse(out), let e = j["edits"] as? [[String: Any]] else { say("- INVALID JSON: \(out)"); continue }
    let cats = Set(e.compactMap { $0["category"] as? String })
    let good = e.isEmpty ? k.ok.contains("empty") : !cats.isEmpty && cats.isSubset(of: k.ok)
    if good { agree2 += 1 }
    var line = String(format: "- [%@] %@ %@ (%.1f s)", k.src, good ? "✅" : "❌", e.isEmpty ? "empty" : cats.sorted().joined(separator: ","), dt)
    for ed in e {
      let orig = ed["original"] as? String ?? ""
      if !fold(k.s).contains(fold(orig)) { anchorFail += 1; line += "\n  ✗ V1 anchor: `\(orig)` not in text" }
      line += "\n  \(ed["category"] ?? "") \(ed["decision"] ?? "") `\(orig)` — \(ed["note"] ?? "")"
      for opt in (ed["options"] as? [String]) ?? [] { opts2 += 1; let f = checkOption(opt, original: orig, sentence: k.s, context: k.ctx); if f.isEmpty { opts2Pass += 1 }
        line += "\n  → \(opt)  \(f.isEmpty ? "✓" : "✗ " + f.joined(separator: "; "))" }
    }
    say(line)
  }
  say(String(format: "\n**Call 2:** acceptable %d/%d · V1 anchor fails %d · options passing %d/%d · mean %.2f s", agree2, cases2.count, anchorFail, opts2Pass, opts2, times.reduce(0, +) / Double(max(times.count, 1))))

  // Call 3
  say("\n## Call 3 — attributes")
  var tp = 0, fp = 0, fn = 0, c1fail = 0; times = []
  var facts3: [(Set<String>, String, String, String, String, Bool, String)] = []
  for k in cases3 {
    let (c3, tc) = try constraint(schema3(k.ids))
    let (out, dt) = try await gen(sys3, shots3, u3(k.ids, k.w), c3); times.append(dt)
    guard let j = parse(out), let facts = j["facts"] as? [[String: Any]] else { say("- INVALID JSON: \(out)"); continue }
    var got = Set<String>(); var line = String(format: "- [%@] grammar %.1f s, gen %.1f s", k.src, tc, dt)
    for f in facts {
      let q = f["quote"] as? String ?? "", key = "\(f["subject"] ?? "").\(f["attribute"] ?? "")=\(f["value"] ?? "")"
      let qok = fold(k.w).contains(fold(q)); if !qok { c1fail += 1 }
      facts3.append((k.expect, key, "\(f["subject"] ?? "")", "\(f["attribute"] ?? "") = \(f["value"] ?? "")", q, qok, k.w))
      got.insert(key); line += "\n  \(k.expect.contains(key) ? "✓" : "✗ extra") \(key)  quote: \"\(q)\" \(qok ? "" : "(C1 FAIL: not verbatim)")"
    }
    for m in k.expect.subtracting(got) { line += "\n  · missed \(m)" }
    tp += got.intersection(k.expect).count; fp += got.subtracting(k.expect).count; fn += k.expect.subtracting(got).count
    if facts.isEmpty { line += "\n  (empty)" }
    say(line)
  }
  say(String(format: "\n**Call 3:** correct %d · extra (false) %d · missed %d · C1 quote fails %d · mean gen %.2f s", tp, fp, fn, c1fail, times.reduce(0, +) / Double(max(times.count, 1))))

  // Call 4
  let (c4, t4) = try constraint(schema4); say(String(format: "\n## Call 4 — entail (grammar %.2f s)", t4))
  var agree4 = 0, falseYes = 0; times = []
  for k in cases4 {
    let (out, dt) = try await gen(sys4, shots4, u4(k.q, k.c, k.f), c4); times.append(dt)
    let v = parse(out)?["verdict"] as? String ?? "INVALID"
    let ok = v == k.want || (k.want == "no" && v == "unclear"); if ok { agree4 += 1 }
    if v == "yes" && k.want != "yes" { falseYes += 1 }
    say(String(format: "- %@ %@ / %@ → %@ (want %@, %.1f s)", ok ? "✅" : "❌", k.c, k.f, v, k.want, dt))
  }
  say(String(format: "\n**Call 4:** acceptable %d/%d · false yes %d · mean %.2f s", agree4, cases4.count, falseYes, times.reduce(0, +) / Double(max(times.count, 1))))
  // Full overnight pipeline on Call 3 output: C1 quote exists → name-in-quote → entail (C2) == yes
  say("\n## Pipeline — Call 3 facts through C1 + name check + entail")
  var kept = 0, keptRight = 0, droppedRight = 0
  for (expect, key, subj, fact, q, qok, win) in facts3 {
    // sentence-level name check: the sentence containing the quote must name the character
    let sentOfQuote: String = { let t = NLTokenizer(unit: .sentence); t.string = win; var s = win; t.enumerateTokens(in: win.startIndex..<win.endIndex) { r, _ in if fold(String(win[r])).contains(fold(q)) { s = String(win[r]); return false }; return true }; return s }()
    var why = ""
    if !qok { why = "C1 quote not verbatim" }
    else if !sentOfQuote.lowercased().contains(subj.lowercased()) { why = "name not in sentence" }
    else {
      let (out, _) = try await gen(sys4, shots4, u4(q, subj.capitalized, fact), c4)
      let v = parse(out)?["verdict"] as? String ?? "INVALID"
      if v != "yes" { why = "entail \(v)" }
    }
    let right = expect.contains(key)
    if why.isEmpty { kept += 1; if right { keptRight += 1 } } else if right { droppedRight += 1 }
    say("- \(why.isEmpty ? "KEPT" : "dropped (\(why))") \(key) \(right ? "[correct fact]" : "[wrong fact]")")
  }
  say("\n**Pipeline:** kept \(kept), of which correct \(keptRight) · correct facts lost \(droppedRight)")
  say(String(format: "\nPeak GPU memory: %.2f GB", Double(Memory.peakMemory) / 1e9))
}
let outPath = FileManager.default.currentDirectoryPath + "/prompt-test-\(modelID.split(separator: "/").last ?? "model").md"
try report.write(toFile: outPath, atomically: true, encoding: .utf8)
print("\nwrote \(outPath)")
