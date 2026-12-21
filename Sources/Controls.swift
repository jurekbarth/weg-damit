import SwiftUI

struct AIControls: View {
  @AppStorage("provider") var provider = Provider.codex.rawValue
  @AppStorage("groupProvider") var groupProvider = ""
  @AppStorage("replyProvider") var replyProvider = ""
  @AppStorage("priceProvider") var priceProvider = ""
  @State var pane = 0
  @AppStorage("reviewGroups") var reviewGroups = true
  @AppStorage("model") var model = ""
  @AppStorage("effort") var effort = ""
  @AppStorage("budget") var budget = 0
  @AppStorage("research") var research = true
  @AppStorage("usage") var data = Data()
  @AppStorage("codexPath") var cliPath = ""
  @State var connection = ""
  @State var testing = false
  let models = ModelCatalog.available
  @Environment(\.dismiss) var dismiss
  var body: some View {
    let usage = Usage.today()
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Label("AI settings", systemImage: "slider.horizontal.3").font(.title2.bold())
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.defaultAction).buttonStyle(
          .borderedProminent)
      }
      Picker("Settings", selection: $pane) {
        Text("Routing").tag(0)
        Text("Ollama").tag(1)
        Text("Claude").tag(2)
        Text("Codex").tag(3)
        Text("Usage").tag(4)
      }.labelsHidden().pickerStyle(.segmented)
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          switch pane {
          case 0:
            Text("Default provider for listings").font(.headline)
            Picker("Provider", selection: $provider) {
              ForEach(Provider.allCases, id: \.rawValue) { p in Text(p.rawValue).tag(p.rawValue) }
            }.labelsHidden().pickerStyle(.segmented)
            Text(
              "Changing the default resets the task overrides below. Settings apply to the next request."
            ).font(.caption).foregroundStyle(.secondary)
              .onChange(of: provider) { _, _ in
                groupProvider = ""
                replyProvider = ""
                priceProvider = ""
              }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
              route("Group photos", $groupProvider)
              route("Buyer replies", $replyProvider)
              route("Price research", $priceProvider)
            }
            Toggle("Search the web for comparable offers", isOn: $research)
            Toggle("Review photo groups before generating batch listings", isOn: $reviewGroups)
            Divider()
            Label("Where your data goes", systemImage: "hand.raised").font(.headline)
            Text(
              "Ollama uses this Mac. Codex and Claude send task data to their own services. Select Ollama for every task and disable search to work offline. No automatic provider fallback."
            )
            if research {
              Text(
                (priceProvider.isEmpty ? provider : priceProvider) == "Ollama"
                  ? "Local research sends product search terms through SearXNG to search engines. Photos stay with the listing provider."
                  : "Cloud price research receives the product title. Combined Codex listing and research also uses photos and notes."
              )
            }
          case 1: LocalPanel()
          case 2: ClaudePanel()
          case 3:
            Text("ChatGPT via Codex").font(.headline)
            VStack(alignment: .leading, spacing: 6) {
              HStack {
                Text("Codex CLI").bold()
                TextField("Auto-detect or paste path from which codex", text: $cliPath)
                  .textFieldStyle(
                    .roundedBorder
                  )
                  .onChange(of: cliPath) { _, _ in connection = "" }
                Button("Choose…") {
                  let panel = NSOpenPanel()
                  panel.showsHiddenFiles = true
                  if panel.runModal() == .OK, let url = panel.url { cliPath = url.path }
                }
                Button(testing ? "Testing…" : "Test") {
                  testing = true
                  let path = cliPath
                  Task {
                    let result = await Task.detached {
                      do {
                        let cli = try CLI.discover(override: path)
                        try cli.checkLogin()
                        return "Connected to ChatGPT · " + cli.executable
                      } catch { return error.localizedDescription }
                    }.value
                    if path == cliPath { connection = result }
                    testing = false
                  }
                }.disabled(testing)
              }
              Text(
                connection.isEmpty
                  ? ((try? CLI.discover(override: cliPath).executable)
                    ?? "No executable found. Paste the path from Terminal.") : connection
              )
              .font(.caption).foregroundStyle(.secondary).textSelection(.enabled).lineLimit(4)
            }
            Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 14) {
              GridRow {
                Text("Model")
                Picker("Model", selection: $model) {
                  Text("Codex default").tag("")
                  ForEach(models, id: \.slug) { m in Text(m.slug).tag(m.slug) }
                  if !model.isEmpty && !models.contains(where: { $0.slug == model }) {
                    Text(model + " (unlisted)").tag(model)
                  }
                }.labelsHidden().onChange(of: model) { _, _ in effort = "" }
              }
              GridRow {
                Text("Reasoning")
                Picker("Reasoning", selection: $effort) {
                  Text("Model default").tag("")
                  ForEach(
                    models.first(where: { $0.slug == model })?.supported_reasoning_levels ?? [],
                    id: \.effort
                  ) { level in
                    Text(level.effort.capitalized).tag(level.effort)
                  }
                }.labelsHidden().disabled(model.isEmpty)
              }
            }
            Text(
              models.isEmpty
                ? "No local model list. Open Codex to refresh its model cache, then reopen settings."
                : "Choose a model to adjust reasoning. Lower effort and skipping research can reduce usage."
            ).font(.callout).foregroundStyle(.secondary)
          default:
            HStack {
              Text("Daily token budget").font(.headline)
              Spacer()
              TextField("Unlimited", value: $budget, format: .number.grouping(.never))
                .textFieldStyle(
                  .roundedBorder
                ).frame(width: 110).multilineTextAlignment(.trailing)
                .onChange(of: budget) { _, n in if n < 0 { budget = 0 } }
            }
            HStack {
              ForEach([0, 25000, 50000, 100000], id: \.self) { n in
                Button(n == 0 ? "Unlimited" : n.formatted()) { budget = n }
              }
            }
            VStack(alignment: .leading, spacing: 9) {
              HStack {
                Text("Today").bold()
                Spacer()
                Text("\(usage.total.formatted()) tokens · \(usage.runs) runs").monospacedDigit()
              }
              if budget > 0 {
                ProgressView(value: Double(min(usage.total, budget)), total: Double(budget))
              }
              Text(
                "Input \(usage.input.formatted()) (\(usage.cached.formatted()) cached)   •   Output \(usage.output.formatted())   •   Last run \(usage.last.formatted())"
              ).font(.callout)
            }.padding().background(accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            Text(
              "Zero means unlimited. WegDamit pauses before the next request once the budget is reached. A running request can exceed it. Counts reported usage across Codex, Claude and Ollama, including cached input. Local tokens are free. Resets at local midnight. Provider limits and billing are separate."
            ).font(.callout).foregroundStyle(.secondary).fixedSize(
              horizontal: false, vertical: true)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(2)
      }.frame(height: 430)
    }.padding(24).frame(width: 590)
  }
  func route(_ title: String, _ selection: Binding<String>) -> some View {
    GridRow {
      Text(title)
      Picker(title, selection: selection) {
        Text("Default (\(provider))").tag("")
        ForEach(Provider.allCases, id: \.rawValue) { p in Text(p.rawValue).tag(p.rawValue) }
      }.labelsHidden()
    }
  }
}
struct AIStatus: View {
  @AppStorage("provider") var provider = "Codex"
  @AppStorage("localModel") var local = "qwen3.5:9b"
  @AppStorage("claudeModel") var claude = "sonnet"
  @AppStorage("model") var model = ""
  @AppStorage("budget") var budget = 0
  @AppStorage("usage") var data = Data()
  @State var show = false
  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { _ in
      let used = Usage.today().total
      Button {
        show = true
      } label: {
        VStack(alignment: .leading, spacing: 6) {
          HStack {
            Label("AI settings", systemImage: "slider.horizontal.3").bold()
            Spacer()
            Text("⌘,").foregroundStyle(.secondary)
          }
          Text(
            provider == "Ollama"
              ? "Ollama · " + local
              : provider == "Claude"
                ? "Claude · " + claude : model.isEmpty ? "Codex default" : model
          ).lineLimit(1).foregroundStyle(.secondary)
          if budget > 0 { ProgressView(value: Double(min(used, budget)), total: Double(budget)) }
          Text(
            budget == 0
              ? "\(used.formatted()) tokens today"
              : "\(used.formatted()) / \(budget.formatted()) today"
          ).font(.caption).monospacedDigit()
        }.padding(12).background(accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
      }.buttonStyle(.plain).keyboardShortcut(",", modifiers: .command)
    }.padding(.horizontal, 12).padding(.bottom, 12).sheet(isPresented: $show) {
      AIControls().tint(accent)
    }
  }
}
struct Publish: View {
  @Binding var item: Item
  @Binding var platform: Int
  @EnvironmentObject var s: Store
  var body: some View {
    let klein = platform == 0
    let name = klein ? "Kleinanzeigen" : "Vinted"
    let text = item.draft.listing(kleinanzeigen: klein)
    let active = klein ? item.onKlein : item.onVinted
    let ready =
      !text.isEmpty && !item.draft.title.isEmpty
      && (Double(item.price.replacingOccurrences(of: ",", with: ".")) ?? -1) >= 0
    Picker("Marketplace", selection: $platform) {
      Text("Kleinanzeigen").tag(0)
      Text("Vinted").tag(1)
    }.pickerStyle(.segmented)
    Text("1   Check the listing").font(.headline)
    if !ready {
      Text("Complete your title, description and numeric asking price first.").foregroundStyle(
        .orange)
    }
    if !item.draft.questions.isEmpty || !item.draft.issues.isEmpty {
      Text(
        [item.draft.issues, item.draft.questions].filter { !$0.isEmpty }.joined(separator: "\n")
      ).foregroundStyle(.orange)
    }
    ForEach(["Title", "Price", "Description"], id: \.self) { field in
      let value = field == "Title" ? item.draft.title : field == "Price" ? item.price : text
      HStack(alignment: .top) {
        Text(field).foregroundStyle(.secondary).frame(width: 82, alignment: .leading)
        Text(value).textSelection(.enabled)
        Spacer()
        CopyButton(value: value)
      }
    }
    Divider()
    Text("2   Post on \(name)").font(.headline)
    Text(
      "Export the folder, upload its numbered JPEGs in order and paste the fields above. Choose category and shipping there. Keep Anzeigen.txt private."
    )
    HStack {
      Button("Export \(item.photos.count) photos & text") { s.export(item) }.disabled(
        !s.exporting.isEmpty)
      Link(
        "Open \(name) ↗",
        destination: URL(
          string: klein ? "https://www.kleinanzeigen.de/" : "https://www.vinted.de/")!)
    }
    Divider()
    Text("3   Track the listing").font(.headline)
    Text("After you publish, update your local inventory here. This button doesn’t post anything.")
    Button(active ? "Listed on \(name) ✓" : "Mark listed on \(name)") {
      if klein { item.onKlein = true } else { item.onVinted = true }
      if item.listed == nil { item.listed = Date() }
    }.disabled(active || !ready || item.sold != nil).buttonStyle(.borderedProminent)
    if active { Button("Go to buyer replies") { s.tab = 2 } }
  }
}

extension Store {
  func groupLabel(_ item: Item) -> String {
    if let i = remaining.firstIndex(of: item.id) { return "Group \(i+1) · \(item.name)" }
    return item.name + " · " + item.id.uuidString.prefix(4)
  }
}
struct QueueControls: View {
  @EnvironmentObject var s: Store
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if s.paused && !s.remaining.isEmpty {
        Text(
          "Select a group to edit notes or prices. Click a photo to move it. Uncheck groups to skip them."
        ).foregroundStyle(.secondary)
        ScrollView(.horizontal) {
          HStack {
            ForEach(s.remaining, id: \.self) { id in
              if let item = s.library.items.first(where: { $0.id == id }) {
                HStack {
                  Toggle(
                    "Include",
                    isOn: Binding(
                      get: { !s.skipped.contains(id) },
                      set: { include in
                        if include { s.skipped.remove(id) } else { s.skipped.insert(id) }
                      })
                  ).labelsHidden().toggleStyle(.checkbox)
                  Button {
                    s.selected = id
                    s.tab = 0
                  } label: {
                    HStack {
                      if let key = item.photos.first { Photo(key: key, size: 36) }
                      VStack(alignment: .leading) {
                        Text(s.groupLabel(item)).lineLimit(1).frame(
                          maxWidth: 160, alignment: .leading)
                        Text("\(item.photos.count) photos").font(.caption).foregroundStyle(
                          .secondary)
                      }
                    }
                  }.buttonStyle(.plain)
                }.padding(8).background(
                  s.selected == id ? accent.opacity(0.18) : Color.secondary.opacity(0.08),
                  in: RoundedRectangle(cornerRadius: 9))
              }
            }
          }
        }
      }
      HStack {
        if s.paused {
          Image(systemName: "pause.circle.fill").foregroundStyle(accent)
        } else {
          ProgressView().controlSize(.small)
        }
        Text(s.pauseRequested ? "Pausing after this step…" : s.busy).lineLimit(1)
        if !s.waiting.isEmpty { Text("+ \(s.waiting.count) queued").foregroundStyle(.secondary) }
        Spacer()
        if !s.remaining.isEmpty {
          Toggle("Pause between listings", isOn: $s.reviewEach).toggleStyle(.checkbox)
        }
        if s.paused {
          Button("Resume") { s.resume() }.buttonStyle(.borderedProminent)
        } else if s.pauseRequested {
          Button("Keep running") { s.resume() }
        } else {
          Button("Pause") { s.pause() }
        }
        Button(s.waiting.isEmpty ? "Stop" : "Stop all") { s.stopAll() }
      }
    }.padding(12).background(.bar)
  }
}

struct ClaudePanel: View {
  @AppStorage("claudeSearx") var searx = false
  @AppStorage("claudePath") var path = ""
  @AppStorage("claudeModel") var model = "sonnet"
  @State var status = ""
  var body: some View {
    Text("Claude Code").font(.headline)
    Picker("Model", selection: $model) {
      Text("Haiku").tag("haiku")
      Text("Sonnet").tag("sonnet")
      Text("Opus").tag("opus")
    }.pickerStyle(.segmented)
    HStack {
      TextField("Auto-detect or paste path from which claude", text: $path).textFieldStyle(
        .roundedBorder)
      Button("Test login") {
        status = "Checking…"
        Task {
          status = await Task.detached {
            do {
              let cli = try Claude.cli()
              try cli.checkLogin(claude: true)
              return "Signed in · " + cli.executable
            } catch { return error.localizedDescription }
          }.value
        }
      }
    }
    Text(status).textSelection(.enabled).font(.callout)
    Text(
      "Uses your installed Claude Code CLI. Run claude auth login in Terminal first. Check that the signed-in account is appropriate for private photos and buyer messages. Account limits and any extra usage settings apply."
    )
    Toggle("Use SearXNG results for Claude pricing", isOn: $searx)
    Text(
      "Optional. Sends the product title and public search snippets to Claude for comparison. Requires the SearXNG setup under Ollama. With this off, Claude uses WebSearch."
    ).font(.caption)
    Text("Choose Claude in Routing to use it. Changing the model here does not switch providers.")
      .foregroundStyle(.secondary)
  }
}
struct LocalPanel: View {
  @AppStorage("localModel") var model = "qwen3.5:9b"
  @AppStorage("searchPort") var port = 18885
  @State var available: [String] = []
  @State var status = ""
  @State var searchStatus = ""
  @State var showHelp = false
  func refresh() {
    status = "Checking Ollama…"
    Task {
      do {
        available = try await Task.detached { try Ollama.installed() }.value
        status =
          available.contains(model)
          ? "Installed on this Mac" : "Choose an installed vision model or pull the selected model."
      } catch { status = error.localizedDescription }
    }
  }
  var body: some View {
    HStack {
      Text("Ollama · localhost:11434").font(.headline)
      Spacer()
      Button("Setup instructions…") { showHelp = true }.sheet(isPresented: $showHelp) {
        SetupHelp()
      }
    }
    HStack {
      Picker("Model", selection: $model) {
        ForEach(available, id: \.self) { name in Text(name).tag(name) }
        if !available.contains(model) { Text(model).tag(model) }
      }.onChange(of: model) { _, _ in refresh() }
      Button("Refresh") { refresh() }
    }.onAppear { refresh() }
    Text(status).font(.callout).textSelection(.enabled)
    HStack {
      Button("Start Ollama") {
        status = "Starting local service…"
        Task {
          do {
            try await LocalSetup.startOllama()
            refresh()
          } catch { status = error.localizedDescription }
        }
      }
      Text("Install the model with Terminal if missing.").font(.callout)
    }
    Text("ollama pull qwen3.5:9b").font(.body.monospaced()).textSelection(.enabled)
    Divider()
    HStack {
      Text("SearXNG port")
      TextField("18885", value: $port, format: .number.grouping(.never)).textFieldStyle(
        .roundedBorder
      ).frame(width: 85)
      Button("Test search") {
        searchStatus = "Searching…"
        Task {
          searchStatus = await Task.detached {
            do {
              let hits = try Market.candidates("Sony WH-1000XM4")
              return "Search connected · \(hits.count) results with € amounts"
            } catch { return error.localizedDescription }
          }.value
        }
      }
    }
    Text(searchStatus).font(.callout)
    Text(
      "Live local pricing needs SearXNG with JSON enabled on this Mac. Test search uses a sample headphone query. Without search, listings still work."
    ).foregroundStyle(.secondary)
  }
}
