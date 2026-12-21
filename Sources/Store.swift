import SwiftUI
import UniformTypeIdentifiers

enum ImportMode { case together, separate, automatic }
@MainActor final class Store: ObservableObject {
  @Published var library = Library() { didSet { save() } }
  @Published var selected: UUID?
  @Published var busy = ""
  @Published var error: String?
  @Published var tab = 0
  struct Job {
    let title: String
    let ids: Set<UUID>
    let run: @MainActor () async throws -> Void
  }
  @Published private(set) var waiting: [Job] = []
  @Published private(set) var processing: Set<UUID> = []
  @Published var notice = ""
  var task: Task<Void, Never>?
  var reserved: Set<UUID> { waiting.reduce(processing) { $0.union($1.ids) } }
  @Published private(set) var pauseRequested = false
  @Published private(set) var paused = false
  @Published private(set) var remaining: [UUID] = []
  @Published var skipped: Set<UUID> = []
  @Published var reviewEach = false
  private var gate: CheckedContinuation<Void, Never>?
  var reviewGroups: Bool { UserDefaults.standard.object(forKey: "reviewGroups") as? Bool ?? true }
  func photoLocked(_ id: UUID) -> Bool {
    reserved.contains(id) && !(paused && remaining.contains(id))
  }
  func pause() { pauseRequested = true }
  func resume() {
    pauseRequested = false
    paused = false
    let continuation = gate
    gate = nil
    continuation?.resume()
  }
  func checkpoint(_ message: String, force: Bool = false) async throws {
    try Task.checkCancellation()
    guard pauseRequested || force else { return }
    let previous = busy
    busy = message
    pauseRequested = false
    paused = true
    await withCheckedContinuation { gate = $0 }
    try Task.checkCancellation()
    busy = previous
  }
  func separatePhoto(_ key: String, from id: UUID) {
    guard !photoLocked(id), let i = library.items.firstIndex(where: { $0.id == id }),
      library.items[i].photos.count > 1, library.items[i].photos.contains(key)
    else { return }
    let fresh = Item(photos: [key])
    library.items[i].photos.removeAll { $0 == key }
    library.items.append(fresh)
    if paused && remaining.contains(id) {
      remaining.append(fresh.id)
      processing.insert(fresh.id)
    }
  }
  func stopAll() {
    waiting.removeAll()
    task?.cancel()
    resume()
  }
  private var writable = false
  let root: URL
  var index: Int? { library.items.firstIndex { $0.id == selected } }
  var file: URL { root.appending(path: "library.json") }
  init(root: URL = URL.applicationSupportDirectory.appending(path: "WegDamit")) {
    self.root = root
    do {
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      if FileManager.default.fileExists(atPath: file.path) {
        library = try JSONDecoder().decode(Library.self, from: Data(contentsOf: file))
      }
      selected = library.items.first?.id
      writable = true
    } catch { self.error = "Library unavailable. Saving disabled. " + error.localizedDescription }
  }
  func save() {
    guard writable else { return }
    do { try JSONEncoder().encode(library).write(to: file, options: .atomic) } catch {
      self.error = error.localizedDescription
    }
  }
  func perform(
    _ title: String, ids: Set<UUID> = [], _ operation: @escaping @MainActor () async throws -> Void
  ) {
    guard writable else { return }
    guard reserved.isDisjoint(with: ids) else {
      notice = "This item is already being processed."
      return
    }
    waiting.append(Job(title: title, ids: ids, run: operation))
    if task == nil { startNext() }
  }
  private func startNext() {
    guard !waiting.isEmpty else {
      pauseRequested = false
      busy = ""
      processing = []
      task = nil
      return
    }
    let job = waiting.removeFirst()
    busy = job.title
    processing = job.ids
    task = Task {
      defer { startNext() }
      do {
        try await checkpoint("Paused before " + job.title)
        try await job.run()
      } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
  }
  func requestDrafts(_ ids: [UUID]) {
    let snapshots = library.items.filter { ids.contains($0.id) && !reserved.contains($0.id) }
    guard !snapshots.isEmpty else { return }
    perform("Starting…", ids: Set(snapshots.map(\.id))) { [self] in try await generate(snapshots) }
  }
  func background<T>(_ work: @escaping () throws -> T) async throws -> T {
    try Task.checkCancellation()
    let job = Task.detached(priority: .userInitiated) { try work() }
    return try await withTaskCancellationHandler(
      operation: {
        let value = try await job.value
        try Task.checkCancellation()
        return value
      }, onCancel: { job.cancel() })
  }
  func choose(add: Bool = false, batch: Bool = false, chat: Bool = false) {
    let p = NSOpenPanel()
    p.allowedContentTypes = [.image]
    p.allowsMultipleSelection = !chat
    guard p.runModal() == .OK else { return }
    if chat { respond(p.url) } else { load(p.urls, add: add, mode: batch ? .automatic : .together) }
  }
  func load(_ urls: [URL], add: Bool = false, mode: ImportMode) {
    guard !urls.isEmpty else { return }
    let folder = root
    let target = selected
    let originalTab = tab
    let focus = task == nil
    perform("Preparing photos…", ids: add ? Set([target].compactMap { $0 }) : []) { [self] in
      let keys = try await background { try Photos.prepare(urls, in: folder) }
      if add {
        guard let i = library.items.firstIndex(where: { $0.id == target }) else { return }
        library.items[i].photos += keys
        return
      }
      let initial = Item(photos: keys)
      library.items.insert(initial, at: 0)
      if selected == nil || (focus && selected == target && tab == originalTab) {
        selected = initial.id
        tab = 0
      }
      processing = [initial.id]
      if mode != .together { try await split(initial, mode: mode) }
    }
  }
  func regroup(_ item: Item, mode: ImportMode) {
    perform("Sorting photos…", ids: [item.id]) { [self] in try await split(item, mode: mode) }
  }
  func split(_ item: Item, mode: ImportMode) async throws {
    guard let item = library.items.first(where: { $0.id == item.id }) else { return }
    let keys = item.photos
    let folder = root
    guard !keys.isEmpty, mode != .together, item.status == "Draft" else { return }
    let groups: [[Int]]
    if mode == .automatic && keys.count > 1 {
      try await checkpoint("Paused before grouping")
      busy = "Grouping \(keys.count) photos…"
      groups = try await background {
        try AI.groups(keys.map { folder.appending(path: $0 + "-thumb.jpg") })
      }
    } else {
      groups = keys.indices.map { [$0 + 1] }
    }
    try Task.checkCancellation()
    guard let i = library.items.firstIndex(where: { $0.id == item.id }),
      library.items[i].photos == keys, library.items[i].status == "Draft",
      AI.valid(groups, keys.count)
    else { throw Problem("Could not split this draft. Photos retained.") }
    var items = groups.map { indices in Item(photos: indices.map { keys[$0 - 1] }) }
    var first = library.items[i]
    first.photos = items[0].photos
    items[0] = first
    library.items.replaceSubrange(i...i, with: items)
    processing = Set(items.map(\.id))
    if mode == .automatic {
      let drafts = items.filter {
        $0.draft.klein.isEmpty && $0.draft.vinted.isEmpty && $0.draft.title.isEmpty
      }
      try await generate(drafts, review: reviewGroups && keys.count > 1)
    }
  }
  func generate(
    _ snapshots: [Item], review: Bool = false,
    writer: @escaping (Item, URL, String) throws -> Draft = AI.draft
  ) async throws {
    let folder = root
    remaining = snapshots.map(\.id)
    processing = Set(remaining)
    skipped = []
    defer {
      remaining = []
      skipped = []
      processing = []
    }
    var previous = Dictionary(uniqueKeysWithValues: snapshots.map { ($0.id, $0) })
    var done = 0
    var wroteLast = false
    while let id = remaining.first {
      let reviewing = done == 0 && review
      try await checkpoint(
        reviewing ? "Review photo groups" : "Paused before next listing",
        force: reviewing
          || (wroteLast && reviewEach && remaining.contains(where: { !skipped.contains($0) })))
      wroteLast = false
      remaining.removeFirst()
      done += 1
      defer { processing.remove(id) }
      guard !skipped.contains(id), let item = library.items.first(where: { $0.id == id }) else {
        continue
      }
      let snapshot = previous.removeValue(forKey: id) ?? Item(photos: item.photos)
      guard item.draft.klein == snapshot.draft.klein, item.draft.vinted == snapshot.draft.vinted,
        item.status == snapshot.status
      else {
        notice = "Skipped a changed listing to preserve your edits."
        continue
      }
      let sales = library.items.filter { $0.sold != nil }.prefix(30).map {
        "\($0.name) • \($0.soldVia) • \($0.finalPrice) EUR"
      }.joined(separator: "\n")
      busy =
        (Options().research ? "Researching & writing" : "Writing")
        + " · \(done) of \(done+remaining.count) · " + String(item.name.prefix(36))
      var result = try await background { try writer(item, folder, sales) }
      if item.draft.title != snapshot.draft.title { result.title = item.draft.title }
      if item.photos.first != snapshot.photos.first { result.cover = 1 }
      applyDraft(result, to: item)
      wroteLast = true
    }
  }
  func applyDraft(_ result: Draft, to original: Item) {
    guard let i = library.items.firstIndex(where: { $0.id == original.id }) else { return }
    var current = library.items[i]
    guard current.photos == original.photos, current.notes == original.notes,
      current.status == original.status
    else {
      notice =
        "Item changed during generation. Your edits are saved. Regenerate for updated results."
      return
    }
    var merged = result
    if current.draft.title != original.draft.title { merged.title = current.draft.title }
    if current.draft.klein != original.draft.klein { merged.klein = current.draft.klein }
    if current.draft.vinted != original.draft.vinted { merged.vinted = current.draft.vinted }
    current.draft = merged
    if current.price == original.price && current.price.isEmpty && result.recommended > 0 {
      current.price = String(result.recommended)
    }
    if result.cover > 0 && result.cover <= current.photos.count {
      current.photos.move(fromOffsets: IndexSet(integer: result.cover - 1), toOffset: 0)
    }
    library.items[i] = current
  }
  func refreshPrice(_ id: UUID) {
    guard Options().research else {
      notice = "Enable price research in AI settings first."
      return
    }
    let provider = Provider.selected("priceProvider")
    perform("Checking prices · " + provider.rawValue, ids: [id]) { [self] in
      guard Options().research && provider == Provider.selected("priceProvider"),
        let before = library.items.first(where: { $0.id == id })
      else { return }
      let snapshot = try await background {
        var draft = before.draft
        try Market.research(&draft, provider: provider)
        return draft
      }
      guard let target = library.items.firstIndex(where: { $0.id == id }) else { return }
      var current = library.items[target]
      guard current.draft.title == before.draft.title, current.draft.klein == before.draft.klein
      else {
        notice = "Listing changed. Refresh prices again."
        return
      }
      guard !snapshot.offers.isEmpty || current.draft.offers.isEmpty else {
        notice = "No new comparisons found. Kept the previous research."
        return
      }
      current.draft.rationale = snapshot.rationale
      current.draft.offers = snapshot.offers
      current.draft.recommended = snapshot.recommended
      library.items[target] = current
    }
  }
  func respond(_ screenshot: URL? = nil) {
    guard let i = index else { return }
    let item = library.items[i]
    perform("Drafting a reply…", ids: [item.id]) { [self] in
      guard let item = library.items.first(where: { $0.id == item.id }) else { return }
      let rules = library.rules
      let result = try await background {
        let temp = FileManager.default.temporaryDirectory.appending(
          path: UUID().uuidString + ".jpg")
        defer { try? FileManager.default.removeItem(at: temp) }
        if let screenshot { try Photos.jpeg(screenshot, size: 1800).write(to: temp) }
        return try AI.reply(item, rules: rules, screenshot: screenshot == nil ? nil : temp)
      }
      guard let target = library.items.firstIndex(where: { $0.id == item.id }) else { return }
      var current = library.items[target]
      guard current == item && rules == library.rules else {
        notice = "Conversation or listing changed. Draft a fresh reply when ready."
        return
      }
      if screenshot != nil { current.incoming = result.buyer }
      current.answer = result.reply
      library.items[target] = current
    }
  }
  @Published private(set) var exporting = Set<UUID>()
  @Published private(set) var exportedCount = 0
  private var exportTask: Task<Void, Never>?
  func cancelExport() { exportTask?.cancel() }
  func export(_ item: Item) { exportItems([item], bulk: false) }
  func exportItems(_ items: [Item], bulk: Bool = true) {
    guard !items.isEmpty, exporting.isEmpty else { return }
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.canCreateDirectories = true
    panel.prompt = "Export"
    panel.message =
      bulk
      ? "Export \(items.count) saved items, each in its own folder. Pending AI changes won’t be included."
      : "Choose where to save this listing and its photos."
    guard panel.runModal() == .OK, let destination = panel.url else { return }
    exporting = Set(items.map(\.id))
    exportedCount = 0
    let source = root
    exportTask = Task {
      defer {
        exporting = []
        exportTask = nil
      }
      do {
        let folder = try await ListingExport.write(items, from: source, to: destination, bulk: bulk)
        { count in
          self.exportedCount = count
        }
        NSWorkspace.shared.open(folder)
      } catch is CancellationError {} catch { self.error = error.localizedDescription }
    }
  }
}

enum ListingExport {
  static func folderName(_ item: Item, number: Int) -> String {
    let invalid = CharacterSet.controlCharacters.union(.init(charactersIn: "/:\\"))
    let name = item.name.components(separatedBy: invalid).joined(separator: " ").split(
      whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    var short = ""
    for character in name {
      if short.utf8.count + character.utf8.count > 160 { break }
      short.append(character)
    }
    return String(format: "%03d", number) + " - " + (short.isEmpty ? "New item" : short)
  }
  static func write(
    _ items: [Item], from source: URL, to destination: URL, bulk: Bool,
    progress: @MainActor (Int) -> Void = { _ in }
  ) async throws -> URL {
    let fm = FileManager.default
    let token = UUID().uuidString
    let staging = destination.appending(path: ".WegDamit-" + token)
    let folder = destination.appending(path: "WegDamit-" + token.prefix(8))
    try fm.createDirectory(at: staging, withIntermediateDirectories: false)
    do {
      for (index, item) in items.enumerated() {
        try Task.checkCancellation()
        let dir = bulk ? staging.appending(path: folderName(item, number: index + 1)) : staging
        if bulk { try fm.createDirectory(at: dir, withIntermediateDirectories: false) }
        for (i, key) in item.photos.enumerated() {
          try Task.checkCancellation()
          guard UUID(uuidString: key) != nil else {
            throw Problem("Invalid photo reference in " + item.name)
          }
          try fm.copyItem(
            at: source.appending(path: key + ".jpg"),
            to: dir.appending(path: String(format: "%02d.jpg", i + 1)))
        }
        try item.exportText.write(
          to: dir.appending(path: "Anzeigen.txt"), atomically: true, encoding: .utf8)
        await progress(index + 1)
      }
      try Task.checkCancellation()
      try fm.moveItem(at: staging, to: folder)
      return folder
    } catch {
      try? fm.removeItem(at: staging)
      throw error
    }
  }
}
