import Foundation

// Essay mode, slice 2 (BUILD-PLAN.md). The tested pipeline, moved over from the live demo unchanged:
// harness config `c6 screen judge2 virtue cues3` (research/13–17). Call 6 (Lead Analyst) → tier threshold →
// C1 exact words → second-pass judge; plus the "people" cue screen. No dilemma cues (Michael: "Leave to Call 6").

// MARK: Results

public struct EssayFlag: Codable, Hashable, Identifiable, Sendable {
  public let paragraph: Int
  public let type: String
  public let subtype: String
  public let tier: Int
  /// nil = proposed by a cue rule (the judge still had to say yes).
  public let confidence: Double?
  /// Your exact words (C1).
  public let evidence: String
  /// One sentence about your words: Call 6's explanation, or the judge's "what the words do".
  public let why: String
  /// "analysis" | "cue screen"
  public let source: String

  /// Stable across re-reviews, so a dismissal sticks.
  public var id: String { "\(type)|\(fold(evidence))" }
  public var displayName: String { EssayTables.display[type] ?? type }
  public var definition: String { EssayTables.defs[type] ?? "" }
  /// Ranking for loudness caps: Tier 1 first, then confidence (cue flags count as 0.7).
  public var rank: Double { Double(4 - tier) + (confidence ?? 0.7) }

  public init(paragraph: Int, type: String, subtype: String, tier: Int, confidence: Double?, evidence: String, why: String, source: String) {
    self.paragraph = paragraph; self.type = type; self.subtype = subtype; self.tier = tier
    self.confidence = confidence; self.evidence = evidence; self.why = why; self.source = source
  }
}

public struct EssayClaim: Codable, Hashable, Sendable {
  public let paragraph: Int
  public let text: String
  public let type: String
  public let stance: String
  public let strength: Int
  public let unverified: Bool
  /// Is it really your exact sentence? (Claims are never paraphrases; this is checked, not assumed.)
  public let verbatim: Bool
  public init(paragraph: Int, text: String, type: String, stance: String, strength: Int, unverified: Bool, verbatim: Bool) {
    self.paragraph = paragraph; self.text = text; self.type = type; self.stance = stance
    self.strength = strength; self.unverified = unverified; self.verbatim = verbatim
  }
}

public struct ParagraphResult: Codable, Hashable, Sendable {
  public var flags: [EssayFlag] = []
  public var claims: [EssayClaim] = []
  /// Everything a check rejected, with the reason (SPEC §2: the rule can always be audited).
  public var dropped: [String] = []
  /// Hidden score, logged for the Phase 2 recap only (SPEC §3.5). Never shown in the writing view.
  public var logicScore: Int?
  public var seconds: Double = 0
  public init() {}
}

// MARK: Tables

public enum EssayTables {
  public static let tiers: [String: (tier: Int, threshold: Double)] = [
    "ad-hominem": (1, 0.8), "straw-man": (1, 0.8), "red-herring": (1, 0.8), "appeal-to-authority": (1, 0.8), "false-dilemma": (1, 0.8),
    "circular-reasoning": (1, 0.8), "slippery-slope": (1, 0.8), "equivocation": (1, 0.8),
    "moving-the-goalposts": (2, 0.6), "no-true-scotsman": (2, 0.6), "appeal-to-emotion": (2, 0.6), "hasty-generalization": (2, 0.6),
    "post-hoc": (2, 0.6), "bandwagon": (2, 0.6), "whataboutism": (2, 0.6), "loaded-question": (2, 0.6), "hedged-consensus": (2, 0.6),
    "gish-gallop": (3, 0.85), "motte-and-bailey": (3, 0.85), "sealioning": (3, 0.85), "kafkatrapping": (3, 0.85)]
  /// Definitions come from this fixed table, never from the model (SPEC §3.3). CC0 text written for the tests;
  /// quotes from Whately/Mill/Jevons replace these where one exists (open item).
  public static let defs: [String: String] = [
    "ad-hominem": "attacks the person or group instead of their argument", "straw-man": "answers a weaker version of the other side's claim",
    "red-herring": "shifts to an irrelevant topic", "appeal-to-authority": "cites someone who is not an expert on the point",
    "false-dilemma": "presents two options as the only ones when others exist", "circular-reasoning": "assumes the conclusion in a premise",
    "slippery-slope": "claims one step leads to an extreme chain without evidence", "equivocation": "shifts the meaning of a word mid-argument",
    "moving-the-goalposts": "changes the standard of proof after it is met", "no-true-scotsman": "redefines a group to exclude counterexamples",
    "appeal-to-emotion": "uses feeling in place of reasons", "hasty-generalization": "draws a rule about a whole group from too little",
    "post-hoc": "assumes that what came first caused what followed", "bandwagon": "argues something is true because many believe it",
    "whataboutism": "deflects by pointing to the other side's faults", "loaded-question": "asks a question that presumes a contested claim",
    "hedged-consensus": "claims a consensus but hedges it with a qualifier such as honest, sensible or thinking, so anyone who disagrees is excluded by definition and the consensus cannot be checked",
    "gish-gallop": "overwhelms with many weak claims", "motte-and-bailey": "retreats to a modest claim after advancing a bold one",
    "sealioning": "makes persistent bad-faith requests for evidence", "kafkatrapping": "treats denial as proof of guilt"]
  public static let display: [String: String] = [
    "ad-hominem": "Ad hominem", "straw-man": "Straw man", "red-herring": "Red herring", "appeal-to-authority": "Appeal to authority",
    "false-dilemma": "False dilemma", "circular-reasoning": "Circular reasoning", "slippery-slope": "Slippery slope", "equivocation": "Equivocation",
    "moving-the-goalposts": "Moving the goalposts", "no-true-scotsman": "No true Scotsman", "appeal-to-emotion": "Appeal to emotion",
    "hasty-generalization": "Hasty generalization", "post-hoc": "Post hoc", "bandwagon": "Bandwagon", "whataboutism": "Whataboutism",
    "loaded-question": "Loaded question", "hedged-consensus": "Hedged consensus", "gish-gallop": "Gish gallop",
    "motte-and-bailey": "Motte and bailey", "sealioning": "Sealioning", "kafkatrapping": "Kafkatrapping"]
}

// MARK: Text helpers

/// Folds typographic variants so exact-word checks don't fail on quote style. Length-preserving in UTF-16,
/// so a range found in the folded text is the same range in the original.
public func fold(_ s: String) -> String {
  var out = String.UnicodeScalarView()
  for u in s.unicodeScalars {
    switch u {
    case "\u{00A0}": out.append(" ")
    case "\u{2019}", "\u{2018}": out.append("'")
    case "\u{201C}", "\u{201D}": out.append("\"")
    default: out.append(u)
    }
  }
  return String(out)
}

/// One prose paragraph of a Markdown document, with where it sits in the file.
public struct EssayParagraph: Hashable, Sendable {
  public let index: Int
  /// Range in the document (UTF-16), first line start to last line end.
  public let range: NSRange
  /// The paragraph as the model sees it: lines joined with one space, list marker removed.
  public let text: String
}

/// Prose paragraphs of a Markdown document. Skips front matter, headings, block quotes (someone else's words),
/// code, tables and HTML comments. A list item is its own paragraph.
public func essayParagraphs(_ doc: String) -> [EssayParagraph] {
  let ns = doc as NSString
  var lines: [(range: NSRange, text: String)] = []
  ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: [.byLines]) { s, r, _, _ in
    lines.append((r, s ?? ""))
  }
  let listMarker = try! NSRegularExpression(pattern: #"^\s*(?:[-*+]|\d+[.)])\s+"#)
  var out: [EssayParagraph] = []
  var block: [(NSRange, String)] = []
  func flush() {
    guard let first = block.first, let last = block.last else { return }
    let joined = block.map { $0.1.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
    let text = joined.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    if text.rangeOfCharacter(from: .letters) != nil {
      let range = NSRange(location: first.0.location, length: NSMaxRange(last.0) - first.0.location)
      out.append(EssayParagraph(index: out.count, range: range, text: text))
    }
    block = []
  }
  var i = 0
  // Front matter: "---" on the first line, up to the next "---" or "...".
  if let f = lines.first, f.text.trimmingCharacters(in: .whitespaces) == "---" {
    var j = 1
    while j < lines.count, !["---", "..."].contains(lines[j].text.trimmingCharacters(in: .whitespaces)) { j += 1 }
    if j < lines.count { i = j + 1 }
  }
  var fence: String?
  var inComment = false
  while i < lines.count {
    let (r, raw) = lines[i]; i += 1
    let t = raw.trimmingCharacters(in: .whitespaces)
    if let f = fence { if t.hasPrefix(f) { fence = nil }; continue }
    if inComment { if t.contains("-->") { inComment = false }; continue }
    if t.hasPrefix("```") || t.hasPrefix("~~~") { flush(); fence = String(t.prefix(3)); continue }
    if t.hasPrefix("<!--") { flush(); if !t.contains("-->") { inComment = true }; continue }
    if t.isEmpty { flush(); continue }
    if t.hasPrefix("#") || t.hasPrefix(">") || t.hasPrefix("|") || t == "---" || t == "***" { flush(); continue }
    let lr = NSRange(location: 0, length: (raw as NSString).length)
    if let m = listMarker.firstMatch(in: raw, range: lr) {
      flush()
      let rest = (raw as NSString).substring(from: m.range.length)
      let restRange = NSRange(location: r.location + m.range.length, length: r.length - m.range.length)
      block.append((restRange, rest))
      continue
    }
    block.append((r, raw))
  }
  flush()
  return out
}

/// Finds your exact words in the document (any whitespace between words, quote style folded).
/// Searches `within` first, then the whole document, so a flag follows your words as you edit.
public func locate(_ evidence: String, in doc: String, near within: NSRange? = nil) -> NSRange? {
  let words = fold(evidence).split(whereSeparator: { $0.isWhitespace }).map(String.init)
  guard !words.isEmpty else { return nil }
  let pattern = words.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: #"\s+"#)
  guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
  let folded = fold(doc)
  let whole = NSRange(location: 0, length: (folded as NSString).length)
  if let w = within, NSMaxRange(w) <= whole.length, let m = re.firstMatch(in: folded, range: w) { return m.range }
  return re.firstMatch(in: folded, range: whole)?.range
}

/// Reads `thesis:` from YAML front matter, if the file has one (Obsidian property).
public func frontMatterThesis(_ doc: String) -> String? {
  let lines = doc.components(separatedBy: "\n")
  guard lines.first?.trimmingCharacters(in: .whitespaces) == "---" else { return nil }
  for l in lines.dropFirst() {
    let t = l.trimmingCharacters(in: .whitespaces)
    if t == "---" || t == "..." { break }
    if t.lowercased().hasPrefix("thesis:") {
      let v = t.dropFirst("thesis:".count).trimmingCharacters(in: .whitespaces)
        .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
      return v.isEmpty ? nil : v
    }
  }
  return nil
}

// MARK: People cue screen (cues3)

enum Cues {
  /// Pattern, case-insensitive?, candidate types, label.
  static let specs: [(String, Bool, [String], String)] = [
    (#"\b(?:every|any|all|no) (?:honest|thinking|reasonable|sensible|rational|candid|impartial|unprejudiced|intelligent|wise|true|real|sincere|enlightened|considerate|reflecting|good|right-thinking) (?:man|men|person|persons|people|mind|minds|christians?|patriots?|citizens?|friends?|lovers?)\b"#, true, ["hedged-consensus"], "every honest man"),
    (#"\b(?:every ?body|every ?one|all the world|all mankind|all men) (?:knows?|agrees?|admits?|allows?|acknowledges?|confesses?)\b|\buniversally (?:acknowledged|admitted|allowed|agreed)\b|\bno one (?:doubts|denies|can deny)\b"#, true, ["bandwagon"], "everyone knows"),
    (#"\b(?:[Ee]very|[Aa]ll|[Nn]o) [A-Z][a-z]+ (?:is|are)\b"#, false, ["hasty-generalization"], "every <Group> is"),
    (#"\b(?:is|are) (?:a |an )?(?:[a-z]+ )?(?:cowards?|knaves?|rogues?|fools?|villains?|liars?|hypocrites?|traitors?|impostors?)\b"#, true, ["ad-hominem"], "insult word"),
  ]
  static let compiled: [(NSRegularExpression, [String], String)] =
    specs.map { (try! NSRegularExpression(pattern: $0.0, options: $0.1 ? [.caseInsensitive] : []), $0.2, $0.3) }
}

/// Cued clauses: each match widened to the nearest . ! ? ; : (verbatim, so C1 holds by construction).
public func screenClauses(_ p: String) -> [(clause: String, types: [String], labels: [String])] {
  let ns = p as NSString
  var out: [(clause: String, types: [String], labels: [String])] = []
  let stops = CharacterSet(charactersIn: ".!?;:")
  for (re, types, label) in Cues.compiled {
    for m in re.matches(in: p, range: NSRange(location: 0, length: ns.length)) {
      var a = m.range.location, b = m.range.location + m.range.length
      while a > 0, let u = UnicodeScalar(ns.character(at: a - 1)), !stops.contains(u) { a -= 1 }
      while b < ns.length, let u = UnicodeScalar(ns.character(at: b)), !stops.contains(u) { b += 1 }
      let clause = ns.substring(with: NSRange(location: a, length: b - a))
        .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "”“\"")))
      if let i = out.firstIndex(where: { $0.clause == clause }) {
        for t in types where !out[i].types.contains(t) { out[i].types.append(t) }
        if !out[i].labels.contains(label) { out[i].labels.append(label) }
      } else {
        out.append((clause, types, [label]))
      }
    }
  }
  return out
}
