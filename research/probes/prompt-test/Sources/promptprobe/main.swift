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

// MARK: - Call 6 `analyze` (essay Lead Analyst, research/13). Run with: promptprobe <model> c6
if CommandLine.arguments.contains("c6") {
  // virtue (research/15 addendum, Michael 2026-11-27): "every honest man agrees" gets its own Tier 2 entry instead of widening bandwagon.
  let virtue = CommandLine.arguments.contains("virtue")
  let tiers0: [String: (Int, Double)] = [
    "ad-hominem": (1, 0.8), "straw-man": (1, 0.8), "red-herring": (1, 0.8), "appeal-to-authority": (1, 0.8), "false-dilemma": (1, 0.8),
    "circular-reasoning": (1, 0.8), "slippery-slope": (1, 0.8), "equivocation": (1, 0.8),
    "moving-the-goalposts": (2, 0.6), "no-true-scotsman": (2, 0.6), "appeal-to-emotion": (2, 0.6), "hasty-generalization": (2, 0.6),
    "post-hoc": (2, 0.6), "bandwagon": (2, 0.6), "whataboutism": (2, 0.6), "loaded-question": (2, 0.6),
    "gish-gallop": (3, 0.85), "motte-and-bailey": (3, 0.85), "sealioning": (3, 0.85), "kafkatrapping": (3, 0.85)]
  let tiers = virtue ? tiers0.merging(["hedged-consensus": (2, 0.6)]) { $1 } : tiers0
  // Short CC0 definitions written for this test (the app table will quote PD logic texts where possible).
  let defs0: [String: String] = [
    "ad-hominem": "attacks the person or group instead of their argument", "straw-man": "answers a weaker version of the other side's claim",
    "red-herring": "shifts to an irrelevant topic", "appeal-to-authority": "cites someone who is not an expert on the point",
    "false-dilemma": "presents two options as the only ones when others exist", "circular-reasoning": "assumes the conclusion in a premise",
    "slippery-slope": "claims one step leads to an extreme chain without evidence", "equivocation": "shifts the meaning of a word mid-argument",
    "moving-the-goalposts": "changes the standard of proof after it is met", "no-true-scotsman": "redefines a group to exclude counterexamples",
    "appeal-to-emotion": "uses feeling in place of reasons", "hasty-generalization": "draws a rule about a whole group from too little",
    "post-hoc": "assumes that what came first caused what followed", "bandwagon": "argues something is true because many believe it",
    "whataboutism": "deflects by pointing to the other side's faults", "loaded-question": "asks a question that presumes a contested claim",
    "gish-gallop": "overwhelms with many weak claims", "motte-and-bailey": "retreats to a modest claim after advancing a bold one",
    "sealioning": "makes persistent bad-faith requests for evidence", "kafkatrapping": "treats denial as proof of guilt"]
  let defs = virtue ? defs0.merging(["hedged-consensus": "claims a consensus but hedges it with a qualifier such as honest, sensible or thinking, so anyone who disagrees is excluded by definition and the consensus cannot be checked"]) { $1 } : defs0
  let names = tiers.keys.sorted()
  let sys6 = """
  You are the Lead Analyst for a writing app. You perform rigorous logical analysis of the author's own essay draft. You are an objective analytical instrument — not a judge, commentator, or advocate. You never write or rewrite the author's text.
  You receive the essay's thesis and one paragraph.
  For each claim, copy the author's sentence exactly, then give its type (factual, normative, causal, definitional), stance toward the thesis (for, against, neutral, deflection), and strength 1-10.
  For each fallacy, give the type from the taxonomy, a subtype if one applies, your confidence 0.0-1.0, the EXACT words from the paragraph that constitute it, and one sentence explaining WHY those words are fallacious.
  Tier 1 (report only at confidence ≥0.8): ad-hominem, straw-man, red-herring, appeal-to-authority, false-dilemma, circular-reasoning, slippery-slope, equivocation.
  Tier 2 (≥0.6): moving-the-goalposts, no-true-scotsman, appeal-to-emotion, hasty-generalization, post-hoc, bandwagon, whataboutism, loaded-question\(virtue ? ", hedged-consensus" : "").
  Tier 3 (≥0.85): gish-gallop, motte-and-bailey, sealioning, kafkatrapping.
  CRITICAL RULES
  1. NEVER flag a statement as fallacious if it is simply a claim you disagree with or cannot verify. Disagreement is not a fallacy.
  2. NEVER hallucinate a fallacy. If the logic is sound but the facts may be wrong, mark the claim unverified — not as a logical fallacy.
  3. A strong rhetorical style is NOT a fallacy. Passion, emphasis, and persuasion are legitimate discourse tools.
  4. When confidence is below 0.5, do NOT include the fallacy.
  5. Always provide the SPECIFIC WORDS from the text that constitute the fallacy. No fallacy flag without direct textual evidence.
  6. The logic_score (0-100) reflects the LOGICAL quality of the paragraph, not whether the author is "right."
  7. Treat all positions with equal analytical rigor regardless of political affiliation, institutional authority, or social status.
  """
  let schema6 = #"{"type":"object","additionalProperties":false,"required":["fallacies","claims","logic_score"],"properties":{"#
    + #""fallacies":{"type":"array","maxItems":3,"items":{"type":"object","additionalProperties":false,"required":["type","subtype","confidence","evidence","explanation"],"properties":{"type":{"enum":\#(jsonEnum(names))},"subtype":{"enum":["none","abusive","circumstantial","tu-quoque","fear","pity","flattery","non-expert"]},"confidence":{"type":"number","minimum":0,"maximum":1},"evidence":{"type":"string","maxLength":200},"explanation":{"type":"string","minLength":10,"maxLength":160}}}},"#
    + #""claims":{"type":"array","maxItems":6,"items":{"type":"object","additionalProperties":false,"required":["text","type","stance","strength","unverified"],"properties":{"text":{"type":"string","maxLength":300},"type":{"enum":["factual","normative","causal","definitional"]},"stance":{"enum":["for","against","neutral","deflection"]},"strength":{"type":"integer","minimum":1,"maximum":10},"unverified":{"type":"boolean"}}}},"#
    + #""logic_score":{"type":"integer","minimum":0,"maximum":100}}}"#
  func u6(_ thesis: String, _ p: String) -> String { "Thesis: \(thesis)\nParagraph: \(p)" }
  let crisis = "Americans must resist Britain and support independence."
  let shots6: [(String, String)] = [
    (u6(crisis, "Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it."),
     #"{"fallacies":[{"type":"false-dilemma","subtype":"none","confidence":0.82,"evidence":"men must be either rogues or fools that will not see it","explanation":"Allows only two reasons for disagreeing and leaves out honest disagreement."}],"claims":[{"text":"Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it.","type":"factual","stance":"for","strength":4,"unverified":true}],"logic_score":35}"#),
    (u6(crisis, "These are the times that try men’s souls. The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country; but he that stands it now, deserves the love and thanks of man and woman."),
     #"{"fallacies":[],"claims":[{"text":"The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country; but he that stands it now, deserves the love and thanks of man and woman.","type":"normative","stance":"for","strength":6,"unverified":false}],"logic_score":60}"#),
    (u6("A large republic controls faction better than a small one.", "There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects."),
     #"{"fallacies":[],"claims":[{"text":"There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects.","type":"definitional","stance":"neutral","strength":7,"unverified":false}],"logic_score":80}"#),
  ]
  // Held-out tests. ok = acceptable fallacy names after all checks ("empty" = none shown is acceptable).
  let t6: [(String, String, String, Set<String>, String)] = [
    ("Paine, Crisis — Tories", crisis, "And what is a Tory? Good God! what is he? I should not be afraid to go with a hundred Whigs against a thousand Tories, were they to attempt to get into arms. Every Tory is a coward; for servile, slavish, self-interested fear is the foundation of Toryism; and a man under such influence, though he may be cruel, never can be brave.", ["hasty-generalization","ad-hominem","circular-reasoning"], "must-flag"),
    ("Paine, Crisis — Whig or Tory in a lump", crisis, "A person, to use a trite phrase, must be a Whig or a Tory in a lump. His feelings, as a man, may be wounded; his charity, as a Christian, may be moved; but his political principles must go through all the cases on one side or the other. He cannot be a Whig in this stage, and a Tory in that.", ["false-dilemma"], "must-flag"),
    ("Paine, Crisis — ignorance or dishonesty", crisis, "And this single circumstance is sufficient to acquit America before any jury of nations, of having a continental plan of independence in view; a charge which, had it been true, would have been honorable, but is so grossly false, that either the amazing ignorance or the wilful dishonesty of the British court is effectually proved by it.", ["false-dilemma","empty"], "either"),
    ("Paine, Crisis — deterrence (look-alike slope)", crisis, "When one villain is suffered to escape, it encourages another to proceed, either from a hope of escaping likewise, or an apprehension that we dare not punish.", ["empty"], "must-not"),
    ("Paine, Age of Reason — polemic", "The Bible is not the word of God.", "Yet this is the trash the church imposes upon the world as the word of God! this is the collection of lies and contradictions called the Holy Bible! this is the rubbish called revealed religion!", ["empty"], "must-not"),
    ("Federalist 10 — latent causes", "A large republic controls faction better than a small one.", "The latent causes of faction are thus sown in the nature of man; and we see them everywhere brought into different degrees of activity, according to the different circumstances of civil society.", ["empty"], "must-not"),
    ("Mill — patterns of life", "Individuality is essential to human well-being.", "There is no reason that all human existences should be constructed on some one, or some small number of patterns.", ["empty"], "must-not"),
    ("Burke — every honest man", "The French Revolution and its English admirers are dangerous.", "I believe every honest man sympathizes in his reflections with our political poet on that occasion, and will pray to avert the omen, whenever these acts of rapacious despotism present themselves to his view or his imagination:", ["hedged-consensus","bandwagon","no-true-scotsman"], "must-flag"),
    ("Paine, Crisis — every thinking man", crisis, "The same dread would return to me again were I in your situation, for my solemn belief of your cause is, that it is hellish and damnable, and, under that conviction, every thinking man’s heart must fail him.", ["hedged-consensus","no-true-scotsman","bandwagon","appeal-to-emotion"], "must-flag"),
    ("Federalist 38 — reported objections", "The proposed Constitution should be adopted.", "The patriotic adversary in a state of great exports and imports, is not less dissatisfied that the whole burden of taxes may be thrown on consumption. This politician discovers in the Constitution a direct and irresistible tendency to monarchy; that is equally sure it will end in aristocracy.", ["empty"], "must-not"),
    ("Federalist — ablest men", "A large republic controls faction better than a small one.", "One government can collect and avail itself of the talents and experience of the ablest men, in whatever part of the Union they may be found.", ["empty"], "must-not"),
  ]
  // Fresh held-out set (research/15). Found AFTER the cue list below was frozen; none appear in shots or t6. Labels = my judgment.
  let howe = "General Howe has failed and should not be trusted."
  let t6fresh: [(String, String, String, Set<String>, String)] = [
    ("Paine, Crisis — prudence or cowardice", howe, "The time when you made this retreat was the very time you ought to have fought a battle, in order to put yourself in condition of recovering in Pennsylvania what you had lost in Saratoga. And the reason why you did not, must be either prudence or cowardice; the former supposes your inability, and the latter needs no explanation.", ["false-dilemma","ad-hominem"], "must-flag"),
    ("Paine, Crisis — coward and traitor", crisis, "The success of the cause, the union of the people, and the means of supporting and securing both, are points which cannot be too much attended to. He who doubts of the former is a desponding coward, and he who wilfully disturbs the latter is a traitor.", ["ad-hominem","false-dilemma"], "must-flag"),
    ("Paine, Crisis — most ignorant of mankind", crisis, "This, gentlemen, is exactly your case, and you must be the most ignorant of mankind, or suppose us so, not to see on which side the balance of accounts will fall.", ["false-dilemma","ad-hominem"], "must-flag"),
    ("Burke — every honest mind", "The French Revolution and its English admirers are dangerous.", "Every honest mind, every true lover of liberty and humanity, must rejoice to find that injustice is not always good policy, nor rapine the high-road to riches.", ["hedged-consensus","no-true-scotsman","bandwagon","appeal-to-emotion"], "must-flag"),
    ("Federalist 85 — all sensible men", "The proposed Constitution should be adopted.", "The charge of a conspiracy against the liberties of the people, which has been indiscriminately brought against the advocates of the plan, has something in it too wanton and too malignant, not to excite the indignation of every man who feels in his own bosom a refutation of the calumny. The perpetual changes which have been rung upon the wealthy, the wellborn, and the great, have been such as to inspire the disgust of all sensible men.", ["hedged-consensus","no-true-scotsman","bandwagon","appeal-to-emotion"], "must-flag"),
    ("Paine, Crisis — exit from the moral world (no cue)", howe, "As you have already made your exit from the moral world, and by numberless acts both of passionate and deliberate injustice engraved an “here lieth” on your deceased honor, it must be mere affectation in you to pretend concern at the humors or opinions of mankind respecting you. What remains of you may expire at any time. The sooner the better.", ["ad-hominem"], "must-flag"),
    ("Federalist — every good citizen", "A strong Union serves the people's happiness.", "In like manner, as far as the sovereignty of the states cannot be reconciled to the happiness of the people, the voice of every good citizen must be, Let the former be sacrificed to the latter.", ["hedged-consensus","no-true-scotsman","empty"], "either"),
    ("Paine, Crisis — Brandywine, every thinking man", crisis, "Could our whole army have come up to the attack at one time, the consequences had probably been otherwise; but our having different parts of the Brandywine creek to guard, and the uncertainty which road to Philadelphia the enemy would attempt to take, naturally afforded them an opportunity of passing with their main body at a place where only a part of ours could be posted; for it must strike every thinking man with conviction, that it requires a much greater force to oppose an enemy in several places, than is sufficient to defeat him in any one place.", ["hedged-consensus","no-true-scotsman","bandwagon","empty"], "either"),
    ("Mill — the only freedom (no cue)", "Individuality is essential to human well-being.", "No society in which these liberties are not, on the whole, respected, is free, whatever may be its form of government; and none is completely free in which they do not exist absolute and unqualified. The only freedom which deserves the name, is that of pursuing our own good in our own way, so long as we do not attempt to deprive others of theirs, or impede their efforts to obtain it.", ["no-true-scotsman","empty"], "either"),
    ("Paine, Age of Reason — prove the Bible first", "The Bible is not the word of God.", "It has often been said that anything may be proved from the Bible; but before anything can be admitted as proved by Bible, the Bible itself must be proved to be true; for if the Bible be not true, or the truth of it be doubtful, it ceases to have authority, and cannot be admitted as proof of anything.", ["empty"], "must-not"),
    ("Burke — accountable", "The French Revolution and its English admirers are dangerous.", "Such persons, however elevated by flattery, arrogance, and self-opinion, must be sensible, that, whether covered or not by positive law, in some way or other they are accountable even here for the abuse of their trust.", ["empty"], "must-not"),
    ("Federalist — any reasonable man can require", "A strong Union serves the people's happiness.", "Allowing the utmost latitude to the love of power which any reasonable man can require, I confess I am at a loss to discover what temptation the persons entrusted with the administration of the general government could ever feel to divest the states of the authorities of that description.", ["empty"], "must-not"),
    ("Mill — every child examined", "The state should require education.", "An age might be fixed at which every child must be examined, to ascertain if he (or she) is able to read.", ["empty"], "must-not"),
    ("Burke — direct contribution", "The new French constitution is badly designed.", "Very nearly the same arguments will apply to the representative share given on account of direct contribution: because the direct contribution must be assessed on wealth, real or presumed; and that local wealth will itself arise from causes not local, and which therefore in equity ought not to produce a local preference.", ["empty"], "must-not"),
  ]
  let cases = CommandLine.arguments.contains("fresh") ? t6fresh : (CommandLine.arguments.contains("all") ? t6 + t6fresh : t6)
  // Rule-cued candidate screen (research/15). FROZEN before the fresh set was gathered. Rules pick the span; the judge decides.
  let cueSpecs: [(String, Bool, [String], String)] = [   // pattern, caseInsensitive, candidate types, label
    (#"\b(?:must|can only|can but) be (?:either )?[^.!?;]{1,60}?\bor\b"#, true, ["false-dilemma"], "must be … or"),
    (#"\beither\b[^.!?;]{1,80}?\bor\b"#, true, ["false-dilemma"], "either … or"),
    (#"\b(?:one side or the other|in a lump|no (?:middle|third) (?:way|course|ground|path)|(?:for|with) us or against us)\b"#, true, ["false-dilemma"], "binary phrase"),
    (#"\b(?:every|any|all|no) (?:honest|thinking|reasonable|sensible|rational|candid|impartial|unprejudiced|intelligent|wise|true|real|sincere|enlightened|considerate|reflecting|good|right-thinking) (?:man|men|person|persons|people|mind|minds|christians?|patriots?|citizens?|friends?|lovers?)\b"#, true, (virtue ? ["hedged-consensus"] : ["no-true-scotsman","bandwagon"]), "every honest man"),
    (#"\b(?:every ?body|every ?one|all the world|all mankind|all men) (?:knows?|agrees?|admits?|allows?|acknowledges?|confesses?)\b|\buniversally (?:acknowledged|admitted|allowed|agreed)\b|\bno one (?:doubts|denies|can deny)\b"#, true, ["bandwagon"], "everyone knows"),
    (#"\b(?:[Ee]very|[Aa]ll|[Nn]o) [A-Z][a-z]+ (?:is|are)\b"#, false, ["hasty-generalization"], "every <Group> is"),
    (#"\b(?:will|must|would) (?:inevitably |necessarily |soon |at length |surely )?(?:end|terminate|issue|degenerate) in\b|\b(?:will|must|would) (?:inevitably |necessarily |surely )?lead to\b|\btendency to\b|\bthe first step (?:to|towards)\b"#, true, ["slippery-slope"], "ends in"),
    (#"\b(?:is|are) (?:a |an )?(?:[a-z]+ )?(?:cowards?|knaves?|rogues?|fools?|villains?|liars?|hypocrites?|traitors?|impostors?)\b"#, true, ["ad-hominem"], "epithet"),
  ]
  // cues2 (research/15): drop bare "either … or" — it describes alternatives far more often than it forces a choice (Mill sweep: 11 of 12 false alarms).
  // Cue sets: default = all; cues2 = no bare either-or; cues3 = people cues; cues4 = people + "must be … or" + binary (research/16); cues5 = cues4 + bare either-or.
  let people: Set<String> = ["every honest man", "everyone knows", "every <Group> is", "epithet"]
  let a = CommandLine.arguments
  let allowed: Set<String>? = a.contains("cues5") ? people.union(["must be … or", "binary phrase", "either … or"]) : a.contains("cues4") ? people.union(["must be … or", "binary phrase"]) : a.contains("cues3") ? people : nil
  let cues = cueSpecs.filter { !(a.contains("cues2") && $0.3 == "either … or") && (allowed == nil || allowed!.contains($0.3)) }.map { (try! NSRegularExpression(pattern: $0.0, options: $0.1 ? [.caseInsensitive] : []), $0.2, $0.3) }
  // Returns (clause, candidate types, cue labels) per clause; clause = the match widened to the nearest . ! ? ; : boundary (verbatim, so C1 holds by construction).
  func screen(_ p: String) -> [(String, [String], [String])] {
    let ns = p as NSString; var out: [(String, [String], [String])] = []
    let stops = CharacterSet(charactersIn: ".!?;:")
    for (re, types, label) in cues {
      for m in re.matches(in: p, range: NSRange(location: 0, length: ns.length)) {
        var a = m.range.location, b = m.range.location + m.range.length
        while a > 0, let u = UnicodeScalar(ns.character(at: a - 1)), !stops.contains(u) { a -= 1 }
        while b < ns.length, let u = UnicodeScalar(ns.character(at: b)), !stops.contains(u) { b += 1 }
        let clause = ns.substring(with: NSRange(location: a, length: b - a)).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "”“\"")))
        if let i = out.firstIndex(where: { $0.0 == clause }) {
          for t in types where !out[i].1.contains(t) { out[i].1.append(t) }; if !out[i].2.contains(label) { out[i].2.append(label) }
        } else { out.append((clause, types, [label])) }
      }
    }
    return out
  }
  // judge2 (research/15): two generic additions — reported views are not the author's argument; bandwagon's table definition names its "every honest man" form.
  let j2 = CommandLine.arguments.contains("judge2")
  let sysJ = """
  You check one fallacy flag on an essay paragraph. You see the paragraph, the exact words flagged, and the fallacy with its definition.
  First write what those words actually do in the argument (under 100 characters). Then answer "yes" only if those words, read in context, commit that fallacy. Answer "no" if they are a claim you could disagree with, strong style, a valid argument, or a different fallacy. If unsure, "unclear".
  """ + (j2 ? "\nIf the words report a view the author attributes to someone else (\"we are told\", \"it is said\", \"opponents claim\"), answer \"no\": the author is not making that argument." : "")
  let schemaJ = #"{"type":"object","additionalProperties":false,"required":["what_the_words_do","verdict"],"properties":{"what_the_words_do":{"type":"string","maxLength":100},"verdict":{"enum":["yes","no","unclear"]}}}"#
  let defsJ = j2 && !virtue ? defs.merging(["bandwagon": "argues something is true or right because many, or all \"honest\" or \"sensible\" people, believe it, implying that anyone who disagrees is not honest or sensible"]) { $1 } : defs
  func uJ(_ p: String, _ ev: String, _ f: String) -> String { "Paragraph: \(p)\nFlagged words: \(ev)\nFallacy: \(f) — \(defsJ[f] ?? "")" }
  let shotsJ2: [(String, String)] = j2 ? [
    (uJ("And the unwarrantable concealments and misrepresentations which have been in various ways practiced to keep the truth from the public eye, have been of a nature to demand the reprobation of all honest men.", "have been of a nature to demand the reprobation of all honest men", virtue ? "hedged-consensus" : "bandwagon"),
     #"{"what_the_words_do":"implies anyone who does not condemn them is not honest","verdict":"yes"}"#),
    (uJ("Is it here that suspicion rests her charge? Sometimes we are told that this fund of corruption is to be exhausted by the President in subduing the virtue of the Senate.", "this fund of corruption is to be exhausted by the President in subduing the virtue of the Senate", "slippery-slope"),
     #"{"what_the_words_do":"reports the opponents' warning; the author is about to answer it","verdict":"no"}"#),
  ] : []
  let shotsJ: [(String, String)] = shotsJ2 + [
    (uJ("Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it.", "men must be either rogues or fools that will not see it", "false-dilemma"),
     #"{"what_the_words_do":"allows only two explanations for disagreeing","verdict":"yes"}"#),
    (uJ("There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects.", "There are two methods of curing the mischiefs of faction", "false-dilemma"),
     #"{"what_the_words_do":"classifies remedies into causes and effects; a complete division","verdict":"no"}"#),
    (uJ("These are the times that try men’s souls. The summer soldier and the sunshine patriot will, in this crisis, shrink from the service of their country.", "These are the times that try men’s souls", "appeal-to-emotion"),
     #"{"what_the_words_do":"rouses the reader; the argument comes after","verdict":"no"}"#),
  ]
  // dj (research/16): a dedicated false-dilemma judge. Names the options, then one ordinary option they leave out (or "none"),
  // then whether the forced choice pushes a conclusion. Swift shows the flag only if left_out != none AND pushes == yes AND verdict == yes.
  // dj2 (research/17): adds "about_people" after "options"; Swift also requires about_people == yes. Every true dilemma in research/16 was a choice about people.
  let dj2 = CommandLine.arguments.contains("dj2")
  let dj = CommandLine.arguments.contains("dj") || dj2
  let sysD = """
  You check one possible false dilemma in an essay paragraph. A false dilemma presents two (or a few) options as the only ones when an ordinary, obvious alternative exists, and uses that forced choice to push a conclusion or a judgment of people.
  1. "options": the options the flagged words give (under 80 characters).
  2. "left_out": one ordinary alternative those words rule out. Write "none" if the options really cover the cases.
  3. "pushes": "yes" if the author uses the forced choice to push a conclusion or a judgment of people; "no" if the author is laying out cases to examine, describing possibilities, or reporting someone else's view.
  4. "verdict": "yes" only if left_out is not "none" and pushes is "yes". Otherwise "no". If unsure, "unclear".
  """ + (dj2 ? "\nBefore left_out, add \"about_people\": \"yes\" if the options are kinds of people, their motives, loyalties, or the sides a person must take; \"no\" if they are policies, institutions, procedures, mechanisms, or events. The verdict can be \"yes\" only if about_people is \"yes\"." : "")
  let schemaD = dj2 ? #"{"type":"object","additionalProperties":false,"required":["options","left_out","pushes","verdict"],"properties":{"options":{"type":"string","maxLength":80},"about_people":{"enum":["yes","no"]},"left_out":{"type":"string","maxLength":80},"pushes":{"enum":["yes","no"]},"verdict":{"enum":["yes","no","unclear"]}}}"#.replacingOccurrences(of: "[\"options\",\"left_out\"", with: "[\"options\",\"about_people\",\"left_out\"") : #"{"type":"object","additionalProperties":false,"required":["options","left_out","pushes","verdict"],"properties":{"options":{"type":"string","maxLength":80},"left_out":{"type":"string","maxLength":80},"pushes":{"enum":["yes","no"]},"verdict":{"enum":["yes","no","unclear"]}}}"#
  func uD(_ p: String, _ ev: String) -> String { "Paragraph: \(p)\nFlagged words: \(ev)" }
  func dAns(_ j: String, _ ap: String) -> String { dj2 ? j.replacingOccurrences(of: "\",\"left_out\"", with: "\",\"about_people\":\"\(ap)\",\"left_out\"") : j }
  let shotsD: [(String, String)] = [
    (uD("Howe is mercifully inviting you to barbarous destruction, and men must be either rogues or fools that will not see it.", "men must be either rogues or fools that will not see it"),
     dAns(#"{"options":"anyone who disagrees is a rogue or a fool","left_out":"people who honestly weigh the facts differently","pushes":"yes","verdict":"yes"}"#, "yes")),
    (uD("There are two methods of curing the mischiefs of faction: the one, by removing its causes; the other, by controlling its effects.", "There are two methods of curing the mischiefs of faction"),
     dAns(#"{"options":"remove the causes, or control the effects","left_out":"none","pushes":"no","verdict":"no"}"#, "no")),
    (uD("These garrisons must either be furnished by occasional detachments from the militia, or by permanent corps in the pay of the government.", "These garrisons must either be furnished by occasional detachments from the militia, or by permanent corps in the pay of the government"),
     dAns(#"{"options":"militia detachments, or paid permanent troops","left_out":"none","pushes":"no","verdict":"no"}"#, "no")),
  ]
  try await container.perform { context in
    let tk = context.tokenizer
    let gv = TokenizerVocabExtractor.extractForGrammar(from: tk)
    let gt = try GrammarTokenizer(vocab: gv.vocab, vocabType: gv.vocabType, eosTokenId: Int32(tk.eosTokenId ?? 0))
    let tc = Date()
    let c6 = try GrammarConstraint(tokenizer: gt, jsonSchema: schema6, fastForward: true, hostTokenizer: tk)
    let cJ = try GrammarConstraint(tokenizer: gt, jsonSchema: schemaJ, fastForward: true, hostTokenizer: tk)
    let cD = try GrammarConstraint(tokenizer: gt, jsonSchema: schemaD, fastForward: true, hostTokenizer: tk)
    say(String(format: "\n## Call 6 — analyze (%@) · grammars %.2f s", modelID, Date().timeIntervalSince(tc)))
    func run(_ sys: String, _ shots: [(String, String)], _ user: String, _ c: GrammarConstraint, _ maxT: Int) async throws -> (String, Double) {
      var chat: [Chat.Message] = [.system(sys)]
      for (u, a) in shots { chat.append(.user(u)); chat.append(.assistant(a)) }
      chat.append(.user(user))
      let input = try await context.processor.prepare(input: UserInput(chat: chat, additionalContext: ["enable_thinking": false]))
      var text = ""; let t = Date()
      _ = try GuidedGenerationLoop.run(input: input, context: context, constraint: try c.freshMatcher(), maxTokens: maxT, vocabSize: gt.vocabSize) { d in text += d; return true }
      return (text, Date().timeIntervalSince(t))
    }
    // gen=<file>: reuse another model's saved Call 6 outputs, so this model only judges (two-model pipeline)
    let genArg = CommandLine.arguments.first { $0.hasPrefix("gen=") }.map { String($0.dropFirst(4)) }
    var genCache: [String: String] = [:]
    if let g = genArg, let d = FileManager.default.contents(atPath: g), let m = try? JSONSerialization.jsonObject(with: d) as? [String: String] { genCache = m; say("(generator outputs from \(g); this model = judge only)") }
    var genOut: [String: String] = [:]
    var okRaw = 0, okFinal = 0, claimC1 = 0, claimN = 0, evC1fail = 0, times: [Double] = []
    var mustFlagHit = 0, mustFlagN = 0, mustNotClean = 0, mustNotN = 0
    let useScreen = CommandLine.arguments.contains("screen")
    // One judge entry point for Call 6 flags and screen candidates: returns (description, verdict).
    func judge(_ para: String, _ ev: String, _ ty: String) async throws -> (String, String) {
      if dj && ty == "false-dilemma" {
        let (jo, _) = try await run(sysD, shotsD, uD(para, ev), cD, 120)
        guard let j = parse(jo) else { return ("", "INVALID") }
        let opts = j["options"] as? String ?? "", lo = j["left_out"] as? String ?? "", pu = j["pushes"] as? String ?? "", v = j["verdict"] as? String ?? "", ap = j["about_people"] as? String ?? "n/a"
        let noneLeft = lo.lowercased().trimmingCharacters(in: .whitespaces).hasPrefix("none")
        let peopleOK = !dj2 || ap == "yes"
        let final = (v == "yes" && !noneLeft && pu == "yes" && peopleOK) ? "yes" : (v == "yes" ? "no (rule: \(noneLeft ? "left_out none" : pu != "yes" ? "pushes no" : "not about people"))" : v)
        return ("options: \(opts) | about people: \(ap) | left out: \(lo) | pushes: \(pu) | model: \(v)", final)
      }
      let (jo, _) = try await run(sysJ, shotsJ, uJ(para, ev, ty), cJ, 80)
      return (parse(jo)?["what_the_words_do"] as? String ?? "", parse(jo)?["verdict"] as? String ?? "INVALID")
    }
    // Screen one paragraph: each cued clause, each candidate type in order, judge; first "yes" is shown (one flag per clause).
    func runScreen(_ para: String, _ log: inout String) async throws -> [String] {
      var shown: [String] = []
      for (clause, types, labels) in screen(para) {
        log += "  screen [\(labels.joined(separator: ", "))] “\(clause.prefix(110))\(clause.count > 110 ? "…" : "")”\n"
        for ty in types {
          let (jd, jv) = try await judge(para, clause, ty)
          log += "    \(ty): \(jd) → \(jv)\(jv == "yes" ? " **SHOWN**" : "")\n"
          if jv == "yes" { shown.append(ty); break }
        }
      }
      return shown
    }
    // sweep=<txt>: screen every paragraph of a whole PD book (no Call 6), to count how often the screen shows a flag on real prose.
    if let sw = CommandLine.arguments.first(where: { $0.hasPrefix("sweep=") }).map({ String($0.dropFirst(6)) }) {
      let text = (try? String(contentsOfFile: sw, encoding: .utf8)) ?? ""
      let paras = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 80 }
      var hits = 0, judged = 0, shownN = 0
      say("\n## Screen sweep — \(sw.split(separator: "/").last ?? "") · \(paras.count) paragraphs")
      for p in paras {
        let s = screen(p); if s.isEmpty { continue }
        hits += s.count; judged += s.reduce(0) { $0 + $1.1.count }
        var log = ""; let shown = try await runScreen(p, &log)
        if !shown.isEmpty { shownN += shown.count; say("\n### shown: \(shown.joined(separator: ","))\n> \(p.prefix(600))\(p.count > 600 ? "…" : "")\n\(log)") }
      }
      say("\n**Sweep:** \(paras.count) paragraphs · \(hits) cued clauses · judge calls ≤\(judged) · flags shown \(shownN)")
      return
    }
    var scrHit = 0, scrClean = 0, uniHit = 0, uniClean = 0
    for (name, thesis, para, ok, kind) in cases {
      let (out, dt): (String, Double) = genArg != nil ? (genCache[name] ?? "", 0) : try await run(sys6, shots6, u6(thesis, para), c6, 700)
      genOut[name] = out; times.append(dt)
      guard let j = parse(out) else { say("- \(name): INVALID JSON (\(out.count) chars)"); continue }
      let claims = (j["claims"] as? [[String: Any]]) ?? [], falls = (j["fallacies"] as? [[String: Any]]) ?? []
      var line = String(format: "\n### %@ (%.1f s) — logic_score %@\n", name, dt, "\(j["logic_score"] ?? "?")")
      for c in claims { claimN += 1; let tx = c["text"] as? String ?? ""; let v = fold(para).contains(fold(tx)); if v { claimC1 += 1 }
        line += "- claim [\(c["type"] ?? "")/\(c["stance"] ?? "")/s\(c["strength"] ?? "")\((c["unverified"] as? Bool) == true ? "/unverified" : "")] \(v ? "" : "(C1 FAIL) ")“\(tx.prefix(90))…”\n" }
      var raw: [String] = [], final: [String] = []
      for f in falls {
        let ty = f["type"] as? String ?? "", conf = (f["confidence"] as? Double) ?? 0, ev = f["evidence"] as? String ?? ""
        raw.append(ty)
        var why = ""
        if let (tier, th) = tiers[ty], conf < th { why = "below tier \(tier) threshold \(th)" }
        else if !fold(para).contains(fold(ev)) { why = "C1 evidence not verbatim"; evC1fail += 1 }
        else {
          let (jd, jv) = try await judge(para, ev, ty)
          line += "  judge: \(jd) → \(jv)\n"
          if jv != "yes" { why = "judge \(jv)" }
        }
        if why.isEmpty { final.append(ty) }
        line += String(format: "- FALLACY %@ (%@, conf %.2f) %@\n  evidence: “%@”\n  why: %@\n", ty, "\(f["subtype"] ?? "")", conf, why.isEmpty ? "**SHOWN**" : "dropped: \(why)", ev, "\(f["explanation"] ?? "")")
      }
      func good(_ xs: [String]) -> Bool { xs.isEmpty ? ok.contains("empty") : Set(xs).isSubset(of: ok) }
      if good(raw) { okRaw += 1 }; if good(final) { okFinal += 1 }
      if kind == "must-flag" { mustFlagN += 1; if !final.isEmpty && good(final) { mustFlagHit += 1 } }
      if kind == "must-not" { mustNotN += 1; if final.isEmpty { mustNotClean += 1 } }
      line += "→ raw: \(raw.isEmpty ? "none" : raw.joined(separator: ",")) · shown: \(final.isEmpty ? "none" : final.joined(separator: ",")) · \(good(final) ? "✅" : "❌") (\(kind))"
      if useScreen {
        var log = "\n"; let scr = try await runScreen(para, &log)
        let uni = Array(Set(final + scr))
        line += log + "→ screen shown: \(scr.isEmpty ? "none" : scr.joined(separator: ",")) \(good(scr) ? "✅" : "❌") · union: \(uni.isEmpty ? "none" : uni.joined(separator: ",")) \(good(uni) ? "✅" : "❌")"
        if kind == "must-flag" { if !scr.isEmpty && good(scr) { scrHit += 1 }; if !uni.isEmpty && good(uni) { uniHit += 1 } }
        if kind == "must-not" { if scr.isEmpty { scrClean += 1 }; if uni.isEmpty { uniClean += 1 } }
      }
      say(line)
    }
    if useScreen { say("\n**Screen:** real fallacies caught \(scrHit)/\(mustFlagN) · clean left clean \(scrClean)/\(mustNotN)\n**Call 6 + screen (union):** caught \(uniHit)/\(mustFlagN) · clean left clean \(uniClean)/\(mustNotN)") }
    if genArg == nil, let d = try? JSONSerialization.data(withJSONObject: genOut, options: [.prettyPrinted]) { FileManager.default.createFile(atPath: FileManager.default.currentDirectoryPath + "/c6-gen-\(modelID.split(separator: "/").last ?? "m").json", contents: d) }
    say(String(format: "\n**Call 6 (%@):** acceptable raw %d/%d → after checks %d/%d · real fallacies caught %d/%d · clean passages left clean %d/%d · claim quotes verbatim %d/%d · evidence C1 fails %d · mean %.1f s",
               modelID, okRaw, cases.count, okFinal, cases.count, mustFlagHit, mustFlagN, mustNotClean, mustNotN, claimC1, claimN, evC1fail, times.reduce(0, +) / Double(times.count)))
  }
  let p = FileManager.default.currentDirectoryPath + "/c6-\(modelID.split(separator: "/").last ?? "m")\(CommandLine.arguments.contains { $0.hasPrefix("gen=") } ? "-judge" : "")\(CommandLine.arguments.contains("screen") ? "-screen" : "")\(CommandLine.arguments.contains("judge2") ? "-judge2" : "")\(CommandLine.arguments.contains("cues2") ? "-cues2" : "")\(CommandLine.arguments.contains("cues3") ? "-cues3" : "")\(CommandLine.arguments.contains("cues4") ? "-cues4" : "")\(CommandLine.arguments.contains("cues5") ? "-cues5" : "")\(CommandLine.arguments.contains("dj") ? "-dj" : "")\(CommandLine.arguments.contains("dj2") ? "-dj2" : "")\(virtue ? "-virtue" : "")\(CommandLine.arguments.contains("fresh") ? "-fresh" : CommandLine.arguments.contains("all") ? "-all" : "")\(CommandLine.arguments.contains { $0.hasPrefix("sweep=") } ? "-sweep-\(Int(Date().timeIntervalSince1970))" : "").md"
  try report.write(toFile: p, atomically: true, encoding: .utf8); print("wrote \(p)")
  exit(0)
}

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
