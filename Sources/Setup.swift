import SwiftUI

enum LocalSetup {
  @MainActor static var service: Process?
  @MainActor static func startOllama() async throws {
    if (try? await Task.detached { try Ollama.installed() }.value) != nil { return }
    if service?.isRunning != true {
      let app = "/Applications/Ollama.app/Contents/Resources/ollama"
      guard
        let cli = try? CLI.discover(
          override: FileManager.default.isExecutableFile(atPath: app) ? app : "", binary: "ollama")
      else { throw Problem("Install Ollama first. See Setup instructions.") }
      let process = cli.process(["serve"], in: FileManager.default.homeDirectoryForCurrentUser)
      process.environment?["OLLAMA_HOST"] = "127.0.0.1:11434"
      process.environment?["OLLAMA_NO_CLOUD"] = "1"
      process.standardOutput = FileHandle.nullDevice
      process.standardError = FileHandle.nullDevice
      process.standardInput = FileHandle.nullDevice
      try process.run()
      service = process
    }
    for _ in 0..<20 {
      try await Task.sleep(nanoseconds: 500_000_000)
      if (try? await Task.detached { try Ollama.installed() }.value) != nil { return }
      if service?.isRunning != true { break }
    }
    throw Problem("Ollama did not start. Open Ollama manually and click Refresh.")
  }
  // The Terminal commands are shown for inspection. No shell is run by WegDamit.
  static let search = #"""
    (
      set -e
      docker info >/dev/null
      if docker container inspect wegdamit-search >/dev/null 2>&1; then
        docker start wegdamit-search
      else
        folder="$HOME/Library/Application Support/WegDamit/Search"
        mkdir -p "$folder"
        if [ ! -f "$folder/settings.yml" ]; then
          printf 'use_default_settings: true\nserver:\n  secret_key: "%s"\n  limiter: false\nsearch:\n  formats: [html, json]\n' "$(uuidgen)" > "$folder/settings.yml"
        fi
        docker run --name wegdamit-search -d --restart unless-stopped -p 127.0.0.1:18885:8080 -v "$folder:/etc/searxng" searxng/searxng@sha256:2b47da01dfc34514f5ccd2f1e20e0577393ab357647e1aeeef3154b8b34275e7
      fi
    )
    """#
}
struct SetupHelp: View {
  @Environment(\.dismiss) var dismiss
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text("Local setup").font(.title2.bold())
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          Text("1   Start Ollama").font(.headline)
          Link(
            "Download Ollama for macOS ↗",
            destination: URL(string: "https://ollama.com/download/mac")!)
          Text(
            "Open Ollama, then run this in Terminal. The download is about 7.6 GB. For less memory, try qwen3.5:4b instead."
          )
          HStack {
            Text("ollama pull qwen3.5:9b").monospaced()
            Spacer()
            CopyButton(value: "ollama pull qwen3.5:9b")
          }
          Text("After it finishes, click Refresh and choose your vision model.")
          Divider()
          Text("2   Optional local price research").font(.headline)
          Text(
            "Start Docker Desktop or OrbStack with a local Docker context. Run the following in Terminal to set up a private SearXNG container on port 18885. This downloads an image and starts the service whenever Docker runs. Search engines receive product terms."
          )
          HStack {
            Text("Terminal commands").bold()
            Spacer()
            CopyButton(value: LocalSetup.search)
          }
          Text(LocalSetup.search).font(.system(.caption, design: .monospaced)).textSelection(
            .enabled
          ).padding(10).background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
          Text(
            "Return to Ollama → Test search. To stop the service, run docker stop wegdamit-search.")
          Divider()
          Text("3   Select Ollama in Routing").font(.headline)
          Text(
            "For offline use, switch off price research. To skip Docker but still search, select Codex or Claude for price research only. Only the product title goes to that provider."
          )
        }.frame(maxWidth: .infinity, alignment: .leading)
      }
    }.padding(20).frame(width: 545, height: 500)
  }
}
