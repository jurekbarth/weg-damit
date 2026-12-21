import AppKit

@main struct Check {
  @MainActor static func main() async throws {
    precondition(AI.valid([[1, 3], [2]], 3))
    precondition(!AI.valid([[1, 2], [2]], 3))
    var listingItem = Item(photos: [])
    precondition(
      AI.cleanDescription("Kratzer. Privatverkauf, keine Garantie oder Rücknahme.") == "Kratzer.")
    precondition(AI.cleanDescription("Privatverkauf mit Kratzer.") == "Privatverkauf mit Kratzer.")
    let footer = Draft.privateSaleNotice
    precondition(listingItem.draft.listing(kleinanzeigen: true).isEmpty)
    listingItem.draft.klein = "Mit Kratzer."
    listingItem.draft.vinted = "Fleck am Ärmel."
    let copied = listingItem.draft.listing(kleinanzeigen: true)
    precondition(copied == "Mit Kratzer.\n\n" + footer)
    precondition(listingItem.draft.listing(kleinanzeigen: false) == "Fleck am Ärmel.\n\n" + footer)
    listingItem.draft.klein = "Mit Kratzer.\n\n" + Draft.previousSaleNotice
    precondition(listingItem.draft.listing(kleinanzeigen: true) == copied)
    precondition(footer.count < Draft.previousSaleNotice.count)
    listingItem.draft.klein = copied
    precondition(listingItem.draft.listing(kleinanzeigen: true) == copied)
    precondition(listingItem.exportText.components(separatedBy: footer).count == 3)
    listingItem.draft.vinted = "  \n"
    precondition(listingItem.draft.listing(kleinanzeigen: false).isEmpty)
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let source = root.appending(path: "image.jpg")
    let canvas = CGContext(
      data: nil, width: 1150, height: 500, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    canvas.setFillColor(NSColor.systemOrange.cgColor)
    canvas.fill(CGRect(x: 0, y: 0, width: 1150, height: 500))
    let dst = CGImageDestinationCreateWithURL(source as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(
      dst, canvas.makeImage()!,
      [
        kCGImagePropertyGPSDictionary: [
          kCGImagePropertyGPSLatitude: 52.0, kCGImagePropertyGPSLatitudeRef: "N",
        ]
      ] as CFDictionary)
    precondition(CGImageDestinationFinalize(dst))
    let ids = try Photos.prepare([source], in: root)
    var sample = Item(photos: ids)
    sample.draft = Draft(title: "Jacke / Blau: M", klein: "Klein", vinted: "Vinted")
    sample.price = "25"
    sample.minimum = "hidden"
    sample.notes = "private"
    sample.messages = [Message(buyer: "buyer", reply: "reply")]
    var sold = sample
    sold.id = UUID()
    sold.sold = Date()
    let destination = root.appending(path: "Test exports")
    try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
    let output = try await ListingExport.write(
      [sample, sold], from: root, to: destination, bulk: true)
    let names = try FileManager.default.contentsOfDirectory(atPath: output.path).sorted()
    precondition(names == ["001 - Jacke Blau M", "002 - Jacke Blau M"])
    for name in names {
      let dir = output.appending(path: name)
      let description = try String(contentsOf: dir.appending(path: "Anzeigen.txt"), encoding: .utf8)
      precondition(
        description == sample.exportText && !description.contains("hidden")
          && !description.contains("private") && !description.contains("buyer"))
      precondition(
        FileManager.default.contentsEqual(
          atPath: dir.appending(path: "01.jpg").path,
          andPath: root.appending(path: ids[0] + ".jpg").path))
    }
    do {
      _ = try await ListingExport.write(
        [sample, Item(photos: [UUID().uuidString])], from: root, to: destination, bulk: true)
      fatalError("Missing photo accepted")
    } catch {}
    let saved = try FileManager.default.contentsOfDirectory(atPath: destination.path)
    precondition(saved == [output.lastPathComponent])
    let image = root.appending(path: ids[0] + "-ai.jpg")
    let props =
      CGImageSourceCopyPropertiesAtIndex(CGImageSourceCreateWithURL(image as CFURL, nil)!, 0, nil)!
      as NSDictionary
    precondition(
      props[kCGImagePropertyGPSDictionary] == nil
        && props[kCGImagePropertyPixelWidth] as? Int == 960)
    var item = Item(photos: ids)
    item.notes = "Fiktiver Test. Orange Farbkarte mit Kratzer. Kein Markenprodukt."
    let data = try JSONEncoder().encode(Library(items: [item]))
    let loaded = try JSONDecoder().decode(Library.self, from: data)
    precondition(loaded.items.first?.notes == item.notes)
    let custom = root.appending(path: "tools with spaces/codex")
    try FileManager.default.createDirectory(
      at: custom.deletingLastPathComponent(), withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(
      at: custom, withDestinationURL: URL(fileURLWithPath: "/usr/bin/true"))
    let resolved = try CLI.discover(
      override: "", inherited: custom.deletingLastPathComponent().path)
    precondition(
      resolved.executable == custom.path
        && resolved.path.hasPrefix(custom.deletingLastPathComponent().path))
    let forced = try CLI.discover(override: custom.path)
    precondition(forced.executable == custom.path)
    do {
      _ = try CLI.discover(override: custom.path + "-missing")
      fatalError("Invalid override accepted")
    } catch is Problem {}
    let store = Store(root: root)
    store.load([source, source, source], mode: .together)
    await store.task?.value
    precondition(store.library.items.count == 1 && store.library.items[0].photos.count == 3)
    let original = store.library.items[0].photos
    store.library.items[0].notes = "retain"
    store.regroup(store.library.items[0], mode: .separate)
    await store.task?.value
    precondition(store.library.items.count == 3 && store.library.items[0].notes == "retain")
    precondition(Store(root: root).library.items.flatMap(\.photos) == original)
    store.load([source, source], mode: .separate)
    await store.task?.value
    precondition(
      store.library.items.count == 5 && store.library.items.allSatisfy { $0.photos.count == 1 })
    // Simulate a delayed result, concurrent edits and an index shift.
    let other = Store(root: root.appending(path: "parallel"))
    let first = Item(photos: ids)
    let second = Item(photos: ids)
    other.library.items = [first, second]
    other.selected = first.id
    var events: [String] = []
    other.perform("first", ids: [first.id]) {
      events.append("started")
      try await other.background { Thread.sleep(forTimeInterval: 0.1) }
      other.applyDraft(
        Draft(title: "Generated", klein: "AI", vinted: "Text", recommended: 70), to: first)
      events.append("finished")
    }
    other.perform("second", ids: [second.id]) { events.append("next") }
    precondition(other.waiting.count == 1 && other.reserved.count == 2)
    while events.isEmpty { await Task.yield() }
    other.selected = second.id
    other.tab = 2
    other.library.items[0].price = "49"
    other.library.items[0].draft.klein = "My text"
    other.library.items[1].notes = "Second"
    other.library.items.insert(Item(photos: ids), at: 0)
    while let active = other.task { await active.value }
    precondition(other.selected == second.id && other.tab == 2)
    precondition(
      other.library.items[1].price == "49" && other.library.items[1].draft.klein == "My text")
    precondition(
      other.library.items[1].draft.vinted == "Text" && other.library.items[2].notes == "Second")
    precondition(events == ["started", "finished", "next"] && other.reserved.isEmpty)
    other.applyDraft(Draft(title: "Outdated"), to: second)
    precondition(other.library.items[2].draft.title.isEmpty && !other.notice.isEmpty)
    other.perform("cancel") { try await Task.sleep(nanoseconds: 500_000_000) }
    other.perform("never") { fatalError("Stopped queue ran") }
    other.stopAll()
    await other.task?.value
    precondition(other.busy.isEmpty && other.waiting.isEmpty && other.error == nil)
    let review = Store(root: root.appending(path: "review"))
    let a = Item(photos: ["A", "B"])
    let b = Item(photos: ["C"])
    review.library.items = [a, b]
    review.perform("Review", ids: [a.id, b.id]) {
      try await review.generate([a, b], review: true) { value, _, _ in
        Draft(
          title: "Generated", klein: value.notes, vinted: value.photos.joined(), recommended: 42)
      }
    }
    while !review.paused && review.task != nil { await Task.yield() }
    precondition(review.paused && review.remaining.count == 2 && !review.photoLocked(a.id))
    review.library.items[0].notes = "Kratzer"
    review.library.items[0].draft.title = "My title"
    review.library.items[0].price = "50"
    review.separatePhoto("B", from: a.id)
    precondition(review.remaining.count == 3)
    review.skipped.insert(b.id)
    review.reviewEach = true
    review.resume()
    while !review.paused && review.task != nil { await Task.yield() }
    precondition(review.paused && review.library.items[0].draft.title == "My title")
    precondition(
      review.library.items[0].draft.klein == "Kratzer" && review.library.items[0].price == "50")
    review.resume()
    await review.task?.value
    precondition(
      review.library.items[1].draft.title.isEmpty && review.library.items[2].draft.vinted == "B")
    precondition(!review.paused && review.remaining.isEmpty)
    var ran = false
    review.perform("Current") { review.pause() }
    review.perform("Next") { ran = true }
    while !review.paused && review.task != nil { await Task.yield() }
    precondition(review.paused && !ran)
    review.resume()
    await review.task?.value
    precondition(ran)
    review.perform("Stop test") {
      try await review.checkpoint("Review", force: true)
      fatalError("continued")
    }
    while !review.paused && review.task != nil { await Task.yield() }
    review.stopAll()
    await review.task?.value
    precondition(!review.paused && review.busy.isEmpty && review.error == nil)
    if CommandLine.arguments.contains("--batch") {
      let urls = try ["bicycle", "headphones"].map { symbol in
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!
          .withSymbolConfiguration(.init(pointSize: 200, weight: .medium))!
        let url = root.appending(path: symbol + ".tiff")
        try image.tiffRepresentation!.write(to: url)
        return url
      }
      store.load(urls, mode: .automatic)
      while store.task != nil && !store.paused { try await Task.sleep(nanoseconds: 50_000_000) }
      if store.paused { store.resume() }
      await store.task?.value
      if let error = store.error {
        print(error)
        exit(1)
      }
      print("AI groups:", store.library.items.prefix(2).map { $0.name })
      precondition(
        store.library.items.count == 7
          && store.library.items.prefix(2).allSatisfy {
            $0.photos.count == 1
              && (!$0.draft.klein.isEmpty || !$0.draft.issues.isEmpty
                || !$0.draft.questions.isEmpty)
          })
    }
    if CommandLine.arguments.contains("--blocked") {
      guard Options().budget == 1, Usage.today().total >= 1 else {
        fatalError("Expected existing test usage")
      }
      do {
        _ = try AI.reply(item, rules: "", screenshot: nil)
        fatalError("budget missed")
      } catch let error as Problem {
        precondition(error.localizedDescription.hasPrefix("Daily token budget reached"))
        print("Request blocked before Codex launch")
      }
      return
    }
    let key = "test." + UUID().uuidString
    let prefs = UserDefaults(suiteName: key)!
    defer { prefs.removePersistentDomain(forName: key) }
    prefs.set("gpt-6.2-sol", forKey: "model")
    prefs.set("low", forKey: "effort")
    prefs.set(500, forKey: "budget")
    if !CommandLine.arguments.contains("-provider") {
      prefs.set("Ollama", forKey: "provider")
      precondition(Provider.selected("groupProvider", defaults: prefs) == .local)
      prefs.set("Claude", forKey: "replyProvider")
      precondition(Provider.selected("replyProvider", defaults: prefs) == .claude)
      precondition(Provider.selected("priceProvider", defaults: prefs) == .local)
    }
    precondition(Market.supported(109.99, by: "109,99 € VB"))
    precondition(!Market.supported(9.99, by: "109,99 € VB"))
    precondition(!Market.supported(249, by: "Neupreis: 249 €"))
    precondition(!Market.supported(5.5, by: "90 € + Versand ab 5,50 €"))
    let fake = [100, 90, 110, 999].map {
      Market.Candidate(title: "Test", url: "https://example.org/\($0)", snippet: "\($0) € VB")
    }
    var matches = [100, 90, 110, 999].enumerated().map {
      Market.Selection.Match(index: $0.offset, price: Double($0.element))
    }
    matches += [
      .init(index: 0, price: 100), .init(index: 99, price: 90), .init(index: -1, price: 10),
    ]
    let p = Market.price(
      .init(matches: matches), results: fake,
      empty: .init(offers: [], recommended: 0, rationale: ""))
    precondition(
      p.recommended == 100 && p.offers.count == 3 && !p.offers.contains(where: { $0.sold }))
    if let n = CommandLine.arguments.firstIndex(of: "--search-fixture") {
      let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[n + 1]))
      let object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
      let rows = object["results"] as! [[String: Any]]
      let inputs = rows.compactMap { row -> Market.Candidate? in
        guard let snippet = row["content"] as? String, snippet.contains("€"),
          let url = row["url"] as? String, let title = row["title"] as? String
        else { return nil }
        return .init(title: title, url: url, snippet: snippet)
      }
      let output = try Market.compare("Sony WH-1000XM4", results: inputs, provider: .local)
      print("Saved search:", output.recommended, output.offers.map { $0.price }, output.rationale)
      if output.recommended == 0 { exit(1) }
    }
    if CommandLine.arguments.contains("--market") {
      var draft = Draft(
        title: "Sony WH-1000XM4", klein: "Schwarz, mit Etui, leichte Gebrauchsspuren.")
      do {
        try Market.research(&draft, provider: .selected("priceProvider"))
        print("Pricing", draft.recommended, draft.offers.map { $0.price }, draft.rationale)
        if draft.recommended == 0 { exit(1) }
      } catch {
        print(error.localizedDescription)
        exit(1)
      }
    }
    let settings = Options(prefs)
    precondition(
      settings.flags.contains("gpt-6.2-sol")
        && settings.flags.contains("model_reasoning_effort=\"low\""))
    let event =
      #"{"type":"turn.completed","usage":{"input_tokens":225,"cached_input_tokens":130,"output_tokens":25,"reasoning_output_tokens":15}}"#
    Usage.account("diagnostic\n" + event, defaults: prefs)
    try Usage.today(prefs).check(settings.budget)
    Usage.account(event, defaults: prefs)
    let u = Usage.today(prefs)
    precondition(u.total == 500 && u.cached == 260 && u.runs == 2 && u.last == 250)
    do {
      try u.check(settings.budget)
      fatalError("budget missed")
    } catch is Problem {}
    try u.check(0)
    var yesterday = u
    yesterday.day = Date().addingTimeInterval(-100000)
    prefs.set(try JSONEncoder().encode(yesterday), forKey: "usage")
    precondition(Usage.today(prefs).total == 0)
    print("Local tests passed. Available models:", ModelCatalog.available.count)
    if CommandLine.arguments.contains("--prices") {
      item.notes =
        "Synthetischer Preis-Test: Sony WH-1000XM4 schwarz, gebraucht, Kratzer am Bügel, mit Etui, keine Kabel. Bild ist Platzhalter."
      do {
        let d = try AI.draft(item, root: root, sales: "")
        print(d.recommended, d.offers.map { $0.url }, d.rationale)
      } catch {
        print(error.localizedDescription)
        exit(1)
      }
    }
    if CommandLine.arguments.contains("--live") {
      do {
        item.draft = try AI.draft(item, root: root, sales: "")
        print(item.draft.title, item.draft.klein)
        item.incoming = "Ist die Karte makellos?"
        print(try AI.reply(item, rules: "Kurz antworten", screenshot: nil))
      } catch {
        print(error.localizedDescription)
        exit(1)
      }
    }
  }
}
