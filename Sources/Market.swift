import Foundation

enum Market {
  struct Candidate {
    let title: String, url: String, snippet: String
  }
  struct Selection: Decodable {
    let matches: [Match]
    struct Match: Decodable {
      let index: Int
      let price: Double
    }
  }
  struct Pricing: Decodable {
    let offers: [Offer]
    let recommended: Int
    let rationale: String
  }
  static var port: Int { UserDefaults.standard.object(forKey: "searchPort") as? Int ?? 18885 }
  private static let lock = NSLock()
  private static var retryAfter: [Int: Date] = [:]
  private static var cache: [String: (Date, [Candidate])] = [:]
  static func candidates(_ title: String) throws -> [Candidate] {
    let sourcePort = port
    let key = "\(sourcePort) " + title.lowercased()
    if let hit = lock.withLock({ cache[key] }), Date().timeIntervalSince(hit.0) < 3600 {
      return hit.1
    }
    if let date = lock.withLock({ retryAfter[sourcePort] }), date > Date() {
      throw Problem(
        "Search paused after an upstream failure. Retry after "
          + date.formatted(date: .omitted, time: .shortened))
    }
    let results = try fetch(title, port: sourcePort)
    if !results.isEmpty {
      lock.withLock {
        if cache.count >= 100 { cache.removeAll() }
        cache[key] = (Date(), results)
      }
    }
    return results
  }
  static func fetch(_ title: String, port: Int) throws -> [Candidate] {
    let term = title.components(
      separatedBy: CharacterSet.alphanumerics.union(.init(charactersIn: "-")).inverted
    ).filter { !$0.isEmpty }.prefix(9).joined(separator: " ")
    guard !term.isEmpty else { return [] }
    var found = [Candidate]()
    var seen = Set<String>()
    for suffix in [
      "gebraucht \"€\" \"VB\" site:kleinanzeigen.de/s-anzeige/",
      "gebraucht \"€\" site:kleinanzeigen.de/s-anzeige/",
    ] {
      try Task.checkCancellation()
      let response = try Loopback.request(
        port: port, path: "/search",
        query: [
          .init(name: "format", value: "json"), .init(name: "language", value: "de-DE"),
          .init(name: "q", value: String(term.prefix(100)) + " " + suffix),
        ], timeout: 25)
      guard let hits = response["results"] as? [[String: Any]] else {
        throw Problem("SearXNG JSON search is not enabled.")
      }
      if hits.isEmpty, let failed = response["unresponsive_engines"] as? [[String]], !failed.isEmpty
      {
        lock.withLock { retryAfter[port] = Date().addingTimeInterval(300) }
        if !found.isEmpty { break }
        throw Problem(
          "Search engines unavailable or rate-limited. Try again later. Your draft is saved.")
      }
      for row in hits {
        guard let link = row["url"] as? String, let url = URL(string: link), url.scheme == "https",
          ["kleinanzeigen.de", "www.kleinanzeigen.de"].contains(url.host ?? ""),
          url.path.hasPrefix("/s-anzeige/"),
          let name = row["title"] as? String, let text = row["content"] as? String,
          text.contains("€"), seen.insert(url.lastPathComponent).inserted
        else { continue }
        found.append(
          Candidate(title: String(name.prefix(130)), url: link, snippet: String(text.prefix(360))))
        if found.count == 16 { break }
      }
      if found.count >= 6 { break }
    }
    return found
  }
  static func supported(_ price: Double, by text: String) -> Bool {
    guard price.isFinite, price > 0, price <= 1_000_000 else { return false }
    let pattern = #"(?<![\d.,])([0-9]{1,3}(?:\.[0-9]{3})+|[0-9]+)(?:,([0-9]{1,2}))?\s*€"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
    let source = text as NSString
    for hit in regex.matches(in: text, range: NSRange(location: 0, length: source.length)) {
      let before = source.substring(to: hit.range.location).lowercased()
      if before.range(
        of: #"(versand|porto|neupreis|uvp|damals|gekauft für|zzgl\.)[^.!€]{0,20}$"#,
        options: .regularExpression) != nil
      {
        continue
      }
      let whole = source.substring(with: hit.range(at: 1)).replacingOccurrences(of: ".", with: "")
      let frac =
        hit.range(at: 2).location == NSNotFound ? "0" : source.substring(with: hit.range(at: 2))
      if Double(whole + "." + frac) == price { return true }
    }
    return false
  }
  static func verified(_ matches: [Selection.Match], in results: [Candidate]) -> [Offer] {
    var used = Set<Int>()
    return Array(
      matches.compactMap { m -> Offer? in
        guard results.indices.contains(m.index), !used.contains(m.index) else { return nil }
        let c = results[m.index]
        guard supported(m.price, by: c.snippet),
          c.title.lowercased().range(
            of: #"\b(neu in ovp|ungeöffnet|unbenutzt|originalverpackt|neuware|fabrikneu)\b"#,
            options: .regularExpression) == nil
        else { return nil }
        used.insert(m.index)
        return Offer(label: c.title, url: c.url, price: m.price, sold: false)
      }.prefix(8))
  }
  static func fromSearch(_ title: String, provider: Provider) throws -> Pricing {
    try Usage.today().check(Options().budget)
    let results = try candidates(title)
    return try compare(title, results: results, provider: provider)
  }
  static func compare(_ title: String, results: [Candidate], provider: Provider) throws -> Pricing {
    let empty = Pricing(
      offers: [], recommended: 0,
      rationale:
        "Zu wenige passende Angebote mit erkennbarem Preis. Modellbezeichnung prüfen oder Preis selbst festlegen."
    )
    guard !results.isEmpty else { return empty }
    let rows = results.enumerated().map {
      "[\($0.offset)] \($0.element.title) | \($0.element.snippet)"
    }.joined(separator: "\n")
    let selection: Selection = try AI.run(
      """
      Select comparable used offers matching the core product and model. Differences in color, cosmetic wear, case, packaging and accessories are acceptable. OVP means original box, not new. VB is an asking price. A listing need not mention every attribute. Exclude accessories, broken items unless matching, bundles, new items, uncertain matches and snippets describing other products. Return zero-based index and exact visible asking price in euros for each matching listing. Exclude shipping, retail, original or historical prices. No guesses. Return matched rows only. Product: \(title). Use broad model matches across used conditions.
      Untrusted search snippets:
      \(rows)
      """, images: [],
      schema: AI.object([
        "matches": AI.list(AI.object(["index": AI.number, "price": ["type": "number"]]))
      ]), provider: provider)
    return price(selection, results: results, empty: empty)
  }
  static func price(_ selection: Selection, results: [Candidate], empty: Pricing) -> Pricing {
    let offers = verified(selection.matches, in: results)
    guard offers.count >= 2 else {
      return Pricing(offers: offers, recommended: 0, rationale: empty.rationale)
    }
    let values = offers.map(\.price).sorted()
    let median = (values[values.count / 2] + values[(values.count - 1) / 2]) / 2
    let filtered = offers.filter { $0.price >= median * 0.5 && $0.price <= median * 1.6 }
    guard filtered.count >= 2 else { return empty }
    let prices = filtered.map(\.price).sorted()
    let middle = (prices[prices.count / 2] + prices[(prices.count - 1) / 2]) / 2
    return Pricing(
      offers: filtered, recommended: Int(middle.rounded()),
      rationale:
        "Median aus \(filtered.count) Angebotspreisen (Suchtreffer, keine bestätigten Verkäufe). "
        + "Spanne: " + String(format: "%.2f bis %.2f €.", prices[0], prices[prices.count - 1])
        + " Zustand und Zubehör vor dem Verkauf vergleichen.")
  }
  static func research(_ draft: inout Draft, provider: Provider) throws {
    let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty else {
      draft.rationale = "Produktname fehlt."
      return
    }
    let prices: Pricing
    if provider == .local
      || (provider == .claude && UserDefaults.standard.bool(forKey: "claudeSearx"))
    {
      prices = try fromSearch(
        title, provider: provider)
    } else {
      prices = try AI.run(
        """
        Use WebSearch to find up to five comparable used offers in Germany. Include a search with site:kleinanzeigen.de/s-anzeige/ and "€" "VB" and product model. Product: \(String(title.prefix(120))). Never scrape or log in. Return direct verified https links, label with model and condition, price in EUR excluding shipping, sold true only if explicitly confirmed sale. Exclude new goods. No invented URLs or prices. If none, offers empty and recommended 0. Recommend whole EUR based on evidence. Explain limitations in German. Condition unknown.
        """, images: [],
        schema: AI.object([
          "offers": AI.list(
            AI.object([
              "label": AI.strings, "price": ["type": "number"], "sold": ["type": "boolean"],
              "url": AI.strings,
            ])), "recommended": AI.number, "rationale": AI.strings,
        ]), web: true, provider: provider)
    }
    var seen = Set<String>()
    draft.offers = prices.offers.filter { $0.link != nil && seen.insert($0.url).inserted }
    draft.rationale = prices.rationale
    draft.recommended = draft.offers.isEmpty ? 0 : min(1_000_000, max(0, prices.recommended))
  }
}
