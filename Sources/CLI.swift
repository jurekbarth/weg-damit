import Foundation

struct CLI {
  let executable: String
  let path: String
  static func discover(
    override: String = UserDefaults.standard.string(forKey: "codexPath") ?? "",
    binary: String = "codex",
    home: String = NSHomeDirectory(),
    inherited: String = ProcessInfo.processInfo.environment["PATH"] ?? ""
  ) throws -> CLI {
    let fm = FileManager.default
    let nodeRoots = [
      "/.nvm/versions/node", "/.local/share/fnm/node-versions", "/.local/share/mise/installs/node",
      "/.asdf/installs/nodejs",
    ]
    let nodes = nodeRoots.flatMap { suffix -> [String] in
      let root = home + suffix
      return ((try? fm.contentsOfDirectory(atPath: root)) ?? []).sorted {
        $0.localizedStandardCompare($1) == .orderedDescending
      }.map { root + "/" + $0 + (suffix.contains("fnm") ? "/installation/bin" : "/bin") }
    }
    let user = [
      "/.local/bin", "/.npm-global/bin", "/.npm/bin", "/.volta/bin", "/.bun/bin", "/bin",
      "/.local/share/pnpm", "/Library/pnpm", "/.local/share/mise/shims", "/.asdf/shims",
    ].map { home + $0 }
    let dirs =
      inherited.split(separator: ":").map(String.init).filter { $0.hasPrefix("/") } + [
        "/opt/homebrew/bin", "/usr/local/bin",
      ] + user + nodes + [
        "/Applications/Codex.app/Contents/Resources",
        home + "/Applications/Codex.app/Contents/Resources", "/usr/bin", "/bin", "/usr/sbin",
        "/sbin",
      ]
    let custom = (override.trimmingCharacters(in: .whitespacesAndNewlines) as NSString)
      .expandingTildeInPath
    let candidates = custom.isEmpty ? dirs.map { $0 + "/" + binary } : [custom]
    guard
      let exe = candidates.first(where: { candidate in
        var directory: ObjCBool = false
        return candidate.hasPrefix("/") && fm.fileExists(atPath: candidate, isDirectory: &directory)
          && !directory.boolValue && fm.isExecutableFile(atPath: candidate)
      })
    else {
      throw Problem(
        "Cannot find \(binary). Open AI settings and paste the full path from ‘which \(binary)’ in Terminal, then click Test."
      )
    }
    let parent = URL(fileURLWithPath: exe).deletingLastPathComponent().path
    return CLI(executable: exe, path: ([parent] + dirs).joined(separator: ":"))
  }
  func process(_ args: [String], in dir: URL) -> Process {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: executable)
    p.currentDirectoryURL = dir
    p.environment = ["HOME": NSHomeDirectory(), "PATH": path, "LANG": "en_US.UTF-8"]
    p.environment?["USER"] = NSUserName()
    p.environment?["TMPDIR"] = NSTemporaryDirectory()
    p.environment?["SHELL"] = "/bin/zsh"
    p.arguments = args
    return p
  }
  func checkLogin(claude: Bool = false) throws {
    let p = process(
      claude ? ["auth", "status"] : ["login", "status"], in: FileManager.default.temporaryDirectory)
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    p.standardInput = FileHandle.nullDevice
    try p.run()
    let deadline = Date().addingTimeInterval(12)
    while p.isRunning {
      if Task.isCancelled || Date() > deadline {
        p.terminate()
        throw Problem("CLI login check timed out. Check the executable in AI settings.")
      }
      Thread.sleep(forTimeInterval: 0.1)
    }
    let message = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    if claude {
      guard p.terminationStatus == 0,
        let status = try? JSONSerialization.jsonObject(with: Data(message.utf8)) as? [String: Any],
        status["loggedIn"] as? Bool == true, status["authMethod"] as? String == "claude.ai"
      else {
        throw Problem(
          "Sign into Claude Code with your Claude account via claude auth login. No API fallback.")
      }
      return
    }
    guard p.terminationStatus == 0 && message.contains("Logged in using ChatGPT") else {
      throw Problem(
        "Codex found at \(executable). Run ‘codex login’ and choose ChatGPT. API keys are disabled.\n"
          + String(message.prefix(240)))
    }
  }
}
