import Foundation

// Claim inventory (SPEC §3.3, VOCABULARY §E): your claims as your exact sentences, labeled with type and stance
// (Call 6), support found nearby, and coverage notes. Support and coverage come from phrase rules, not the model:
// every entry quotes your own words, so it's extractive and cited by construction (SUGGESTION-CONTRACT Shape 2).
// They're observations, never instructions.

/// Evidence near a claim: a closed-vocabulary kind plus the sentence that shows it, verbatim.
public struct SupportCue: Codable, Hashable, Sendable {
  public let kind: String     // VOCABULARY §E evidence_kind
  public let quote: String    // the sentence containing the cue, exactly as written
  public init(kind: String, quote: String) { self.kind = kind; self.quote = quote }
}

/// One observation about the whole essay, with the words it points to when there are any.
public struct CoverageNote: Hashable, Sendable {
  public enum Kind: String, Sendable { case noCounterargument, counterNoResponse, noSupport }
  public let kind: Kind
  public let text: String
  public let paragraph: Int?
  public let quote: String?
}

enum SupportRules {
  /// kind, pattern. Order is display order. All case-insensitive.
  static let specs: [(String, String)] = [
    ("statistic", #"\b\d+(?:\.\d+)?\s?(?:%|percent\b|per cent\b)|\b\d{1,3}(?:,\d{3})+\b|\b\d+(?:\.\d+)?\s(?:million|billion|thousand|hundred)\b|\b(?:one|two|three|four|five|six|seven|eight|nine|\d+) (?:in|out of) (?:every |)(?:two|three|four|five|six|seven|eight|nine|ten|hundred|\d+)\b|\b(?:twice|three times|half) as (?:many|much|likely)\b"#),
    ("study", #"\b(?:stud(?:y|ies)|research(?:ers)? (?:shows?|found|finds|suggests?)|survey(?:ed|s)?|experiments?|clinical trials?|census|polls?|meta-analys[ie]s|the data (?:show|shows|suggest))\b"#),
    ("expert", #"\baccording to\b|\b(?:dr\.|professor|economists?|scientists?|historians?|experts?|researchers?|physicians?|doctors?|engineers?|scholars?)\s+(?:\w+\s+){0,3}(?:say|says|said|argue|argues|argued|found|find|finds|note|notes|noted|warn|warns|warned|agree|agrees|estimate|estimates|estimated)\b"#),
    ("quotation", #"[\"“][^\"”]{20,}[\"”]"#),
    ("example", #"\b(?:for example|for instance|such as|e\.g\.|consider the case|take the case|a case in point)\b"#),
    ("anecdote", #"\b(?:I remember|I once|when I was|last (?:year|week|month|summer|winter|spring|autumn|fall)|my (?:father|mother|friend|neighbou?r|brother|sister|grandfather|grandmother|son|daughter|wife|husband))\b"#),
    ("analogy", #"\b(?:just as|in the same way|much as|as though|is like|are like|was like|were like)\b"#),
    ("definition", #"\b(?:is defined as|are defined as|by [^.,;]{1,30} I mean|refers to|is the name for)\b"#),
  ]
  static let compiled: [(String, NSRegularExpression)] =
    specs.map { ($0.0, try! NSRegularExpression(pattern: $0.1, options: [.caseInsensitive])) }

  /// Someone else's position, raised in the essay.
  static let counter = try! NSRegularExpression(pattern:
    #"\b(?:some (?:people |readers |critics |)(?:argue|say|claim|believe|object|insist|contend)|critics (?:argue|say|claim|object|contend)|opponents|skeptics|sceptics|it (?:may|might|could|will) be (?:argued|objected|said|urged)|one (?:might|may|could) (?:argue|object|say)|others (?:argue|say|claim|believe|contend)|the objection|an objection|on the other hand)\b"#,
    options: [.caseInsensitive])
  /// A reply to it.
  static let response = try! NSRegularExpression(pattern:
    #"\b(?:but|however|yet|nevertheless|nonetheless|even so|still|this ignores|this overlooks|in fact|on the contrary|I reply|I answer|the answer is|that is not|this is not)\b"#,
    options: [.caseInsensitive])
}

/// Splits a paragraph into sentences, keeping each exactly as written (verbatim).
public func sentences(_ p: String) -> [(range: NSRange, text: String)] {
  let ns = p as NSString
  var out: [(NSRange, String)] = []
  ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: [.bySentences]) { s, r, _, _ in
    let t = (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if !t.isEmpty {
      let lead = (s ?? "").prefix { $0.isWhitespace }.utf16.count
      out.append((NSRange(location: r.location + lead, length: (t as NSString).length), t))
    }
  }
  return out
}

/// Evidence cues in a paragraph: one entry per kind and sentence, each quoting the sentence verbatim.
public func supportCues(in paragraph: String) -> [SupportCue] {
  let ss = sentences(paragraph)
  var out: [SupportCue] = []
  for (kind, re) in SupportRules.compiled {
    for s in ss where re.firstMatch(in: s.text, range: NSRange(location: 0, length: (s.text as NSString).length)) != nil {
      if !out.contains(where: { $0.kind == kind && $0.quote == s.text }) { out.append(SupportCue(kind: kind, quote: s.text)) }
    }
  }
  return out
}

/// Support for one claim: cues in its own paragraph. A quotation cue that IS the claim doesn't count.
public func support(for claim: EssayClaim, paragraphText: String) -> [SupportCue] {
  supportCues(in: paragraphText).filter { !($0.kind == "quotation" && fold($0.quote).contains(fold(claim.text))) }
}

/// A counterargument raised in the essay: an "against" claim from Call 6, or a phrase like "critics argue".
public struct Counter: Hashable, Sendable {
  public let paragraph: Int
  public let quote: String
  public let answered: Bool
}

/// Finds counterarguments and whether each gets a reply (later in its paragraph, or at the start of the next one).
public func counterarguments(claims: [EssayClaim], paragraphs: [String]) -> [Counter] {
  func answered(_ quote: String, in p: Int) -> Bool {
    let text = paragraphs[p] as NSString
    // fold() keeps UTF-16 length, so a range in the folded text is the same range in the original.
    let found = (fold(paragraphs[p]) as NSString).range(of: fold(quote))
    let at: NSRange? = found.location == NSNotFound ? nil : found
    let from = at.map { NSMaxRange($0) } ?? 0
    // A reply word inside the counter sentence itself ("Critics argue X, but...") also counts.
    let inside = at.map { NSRange(location: $0.location + 1, length: max(0, $0.length - 1)) }
    if let inside, SupportRules.response.firstMatch(in: paragraphs[p], range: inside) != nil { return true }
    if from < text.length, SupportRules.response.firstMatch(in: paragraphs[p], range: NSRange(location: from, length: text.length - from)) != nil { return true }
    if p + 1 < paragraphs.count, let first = sentences(paragraphs[p + 1]).first {
      return SupportRules.response.firstMatch(in: first.text, range: NSRange(location: 0, length: (first.text as NSString).length)) != nil
    }
    return false
  }
  var out: [Counter] = []
  for (i, p) in paragraphs.enumerated() {
    var quotes: [String] = []
    for c in claims where c.paragraph == i && c.stance == "against" && c.verbatim { quotes.append(c.text) }
    for s in sentences(p) where SupportRules.counter.firstMatch(in: s.text, range: NSRange(location: 0, length: (s.text as NSString).length)) != nil {
      if !quotes.contains(where: { fold($0).contains(fold(s.text)) || fold(s.text).contains(fold($0)) }) { quotes.append(s.text) }
    }
    for q in quotes { out.append(Counter(paragraph: i, quote: q, answered: answered(q, in: i))) }
  }
  return out
}

/// Coverage notes for the whole essay (SPEC §3.3). Observations, never instructions.
public func coverageNotes(claims: [EssayClaim], paragraphs: [String]) -> [CoverageNote] {
  var out: [CoverageNote] = []
  let counters = counterarguments(claims: claims, paragraphs: paragraphs)
  if counters.isEmpty {
    out.append(CoverageNote(kind: .noCounterargument, text: "No counterargument found.", paragraph: nil, quote: nil))
  }
  for c in counters where !c.answered {
    out.append(CoverageNote(kind: .counterNoResponse, text: "Counterargument with no response found.", paragraph: c.paragraph, quote: c.quote))
  }
  let mine = claims.filter(\.verbatim)
  let bare = mine.filter { c in c.paragraph < paragraphs.count && support(for: c, paragraphText: paragraphs[c.paragraph]).isEmpty }
  if !mine.isEmpty && !bare.isEmpty {
    out.append(CoverageNote(kind: .noSupport, text: bare.count == mine.count
                              ? "No support found for any claim."
                              : "No support found for \(bare.count) of \(mine.count) claims.",
                            paragraph: nil, quote: nil))
  }
  return out
}
