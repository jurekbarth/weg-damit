import SwiftUI

let accent = Color(red: 0.04, green: 0.53, blue: 0.45)
@main struct WegDamit: App {
  @StateObject var store = Store()
  var body: some Scene {
    Window("WegDamit", id: "main") {
      MainView().environmentObject(store).tint(accent).frame(minWidth: 940, minHeight: 680)
    }.defaultSize(width: 1120, height: 800)
  }
}
struct Photo: View {
  @EnvironmentObject var store: Store
  let key: String
  var size: CGFloat = 44
  var body: some View {
    let url = store.root.appending(path: key + "-thumb.jpg")
    if let img = NSImage(contentsOf: url) {
      Image(nsImage: img).resizable().scaledToFill().frame(width: size, height: size).clipShape(
        RoundedRectangle(cornerRadius: 9))
    }
  }
}
struct MainView: View {
  @EnvironmentObject var s: Store
  @AppStorage("reviewGroups") var reviewGroups = true
  @State var query = ""
  @State var hover = false
  @State var dropped: [URL] = []
  @State var deleting = false
  @State var floating = false
  func importChoice(_ title: String, _ detail: String, _ icon: String, _ mode: ImportMode)
    -> some View
  {
    Button {
      let urls = dropped
      dropped = []
      query = ""
      s.load(urls, mode: mode)
    } label: {
      HStack(spacing: 14) {
        Image(systemName: icon).font(.title2).foregroundStyle(accent).frame(width: 30)
        VStack(alignment: .leading, spacing: 4) {
          Text(title).bold()
          Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        Spacer()
        Image(systemName: "chevron.right").foregroundStyle(.secondary)
      }.padding(10).contentShape(Rectangle())
    }.buttonStyle(.bordered)
  }
  var body: some View {
    VStack(spacing: 0) {
      NavigationSplitView {
        VStack(spacing: 0) {
          VStack(alignment: .leading, spacing: 14) {
            Label("WegDamit", systemImage: "shippingbox.fill").font(.title2.bold()).foregroundStyle(
              accent)
            Button {
              s.choose()
            } label: {
              Label("New item", systemImage: "plus").frame(maxWidth: .infinity)
            }.keyboardShortcut("n").buttonStyle(.borderedProminent).controlSize(.large)
            Button {
              s.choose(batch: true)
            } label: {
              Label("AI batch import", systemImage: "square.stack.3d.up").frame(maxWidth: .infinity)
            }
            .help("Group photos and generate drafts with the selected providers")
            if s.exporting.isEmpty {
              Menu {
                let items = s.library.items
                let drafts = items.filter { $0.status == "Draft" }
                let unsold = items.filter { $0.sold == nil }
                Button("All items (\(items.count))…") { s.exportItems(items) }
                Button("Drafts only (\(drafts.count))…") { s.exportItems(drafts) }.disabled(
                  drafts.isEmpty)
                Button("All unsold (\(unsold.count))…") { s.exportItems(unsold) }.disabled(
                  unsold.isEmpty)
                if !query.isEmpty {
                  let matches = items.filter { $0.name.localizedCaseInsensitiveContains(query) }
                  Button("Search results (\(matches.count))…") { s.exportItems(matches) }.disabled(
                    matches.isEmpty)
                }
              } label: {
                Label("Export All", systemImage: "square.and.arrow.up.on.square").frame(
                  maxWidth: .infinity)
              }
              .disabled(s.library.items.isEmpty)
            } else {
              HStack {
                Text("Exporting \(s.exportedCount)/\(s.exporting.count)")
                Spacer()
                Button("Cancel") { s.cancelExport() }
              }
              ProgressView(value: Double(s.exportedCount), total: Double(s.exporting.count))
            }
            TextField("Find an item", text: $query).textFieldStyle(.roundedBorder)
          }.padding()
          List(selection: $s.selected) {
            ForEach(["Draft", "Listed", "Sold"], id: \.self) { state in
              let rows = s.library.items.filter {
                $0.status == state
                  && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))
              }
              if !rows.isEmpty {
                Section("\(state) · \(rows.count)") {
                  ForEach(rows) { item in
                    HStack {
                      if let key = item.photos.first { Photo(key: key) }
                      if s.reserved.contains(item.id) {
                        Image(systemName: "clock").help("Processing or queued")
                      }
                      VStack(alignment: .leading) {
                        Text(item.name).lineLimit(2)
                        Text(
                          item.price.isEmpty
                            ? "\(item.photos.count) photos"
                            : "\(item.sold == nil ? item.price : item.finalPrice) €"
                        ).foregroundStyle(.secondary)
                      }
                    }.tag(item.id)
                  }
                }
              }
            }
          }
          let pending = s.library.items.filter {
            $0.draft.title.isEmpty && $0.sold == nil && !s.reserved.contains($0.id)
          }.map(
            \.id)
          if !pending.isEmpty {
            Button("Generate \(pending.count) pending") {
              s.requestDrafts(pending)
            }.padding(8)
          }
          AIStatus()
          Text("Check AI settings for task providers and data sharing.").font(
            .caption
          ).foregroundStyle(.secondary).padding()
        }.navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 320)
      } detail: {
        if let i = s.index {
          let current = s.library.items[i]
          Editor(
            item: Binding(
              get: {
                s.library.items.first { $0.id == current.id } ?? current
              },
              set: { changed in
                if let n = s.library.items.firstIndex(where: { $0.id == current.id }) {
                  s.library.items[n] = changed
                }
              })
          ).id(current.id)
        } else {
          VStack(spacing: 20) {
            Image(systemName: "photo.stack").font(.system(size: 54)).foregroundStyle(accent)
            Text("What’s ready to go?").font(.largeTitle.bold())
            Text("Drop photos to group with AI, separate by photo or keep together.")
              .foregroundStyle(.secondary)
            HStack {
              Button("Choose photos") { s.choose() }.buttonStyle(.borderedProminent)
              Button("Group & draft with AI") { s.choose(batch: true) }
            }.controlSize(.large)
            Text("Photos → German listings → Buyer replies").font(.callout).foregroundStyle(
              .secondary)
          }.padding(44).background(accent.opacity(0.055), in: RoundedRectangle(cornerRadius: 24))
        }
      }
      .toolbar {
        Button {
          floating.toggle()
          NSApp.keyWindow?.level = floating ? .floating : .normal
        } label: {
          Label("Keep on top", systemImage: floating ? "pin.fill" : "pin")
        }
        Button {
          deleting = true
        } label: {
          Label("Delete item", systemImage: "trash")
        }.disabled(
          s.index == nil
            || s.selected.map { s.reserved.contains($0) || s.exporting.contains($0) } == true)
      }
      if !s.notice.isEmpty {
        HStack {
          Text(s.notice)
          Spacer()
          Button("Dismiss") { s.notice = "" }
        }.padding(10)
      }
      if !s.busy.isEmpty { QueueControls() }
    }
    .overlay {
      if hover {
        RoundedRectangle(cornerRadius: 16).stroke(accent, lineWidth: 4).allowsHitTesting(false)
      }
    }
    .dropDestination(for: URL.self) { urls, _ in
      guard urls.allSatisfy(\.isFileURL) else { return false }
      if urls.count > 1 { dropped = urls } else { s.load(urls, mode: .together) }
      return true
    } isTargeted: {
      hover = $0
    }
    .sheet(isPresented: Binding(get: { !dropped.isEmpty }, set: { if !$0 { dropped = [] } })) {
      VStack(alignment: .leading, spacing: 16) {
        Text("Import \(dropped.count) photos").font(.title2.bold())
        Text("How many things are you selling?").foregroundStyle(.secondary)
        Toggle("Review groups before writing listings", isOn: $reviewGroups)
        importChoice(
          "Group & draft with AI",
          "AI groups views of each item and generates a listing per group.", "sparkles",
          .automatic)
        importChoice(
          "One item per photo", "Create separate drafts immediately, without using AI.",
          "square.grid.2x2", .separate)
        importChoice(
          "Keep together", "All photos show one item. Create a single draft.", "photo.stack",
          .together)
        HStack {
          Spacer()
          Button("Cancel") { dropped = [] }.keyboardShortcut(.cancelAction)
        }
      }.padding(24).frame(width: 490)
    }
    .alert(
      "WegDamit", isPresented: Binding(get: { s.error != nil }, set: { if !$0 { s.error = nil } })
    ) {
      Button("OK") {}
    } message: {
      Text(s.error ?? "")
    }
    .confirmationDialog("Delete this item and its local photos?", isPresented: $deleting) {
      Button("Delete item", role: .destructive) {
        guard let i = s.index else { return }
        let old = s.library.items.remove(at: i)
        s.selected = s.library.items.first?.id
        guard s.error == nil else { return }
        for key in old.photos {
          for suffix in [".jpg", "-ai.jpg", "-thumb.jpg"] {
            try? FileManager.default.removeItem(at: s.root.appending(path: key + suffix))
          }
        }
      }
    }
  }
}
struct CopyButton: View {
  let value: String
  @State var done = false
  var body: some View {
    Button {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(value, forType: .string)
      done = true
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { done = false }
    } label: {
      Label(done ? "Copied" : "Copy", systemImage: done ? "checkmark" : "doc.on.doc")
    }.disabled(value.isEmpty)
  }
}
struct Editor: View {
  @EnvironmentObject var s: Store
  @Binding var item: Item
  @State var replace = false
  @State var regroup = false
  @AppStorage("research") var research = true
  @State var platform = 0
  @State var preview: String?
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        TextField("Item title", text: $item.draft.title).font(.title2.bold()).textFieldStyle(.plain)
        CopyButton(value: item.draft.title)
        Button("Export") { s.export(item) }.disabled(!s.exporting.isEmpty)
      }
      Picker("", selection: $s.tab) {
        Text("Listing").tag(0)
        Text("Pricing").tag(1)
        Text("Publish").tag(4)
        Text("Replies").tag(2)
        Text("Sale").tag(3)
      }.labelsHidden().pickerStyle(.segmented)
      if s.tab == 0 || s.tab == 1 {
        let empty = item.draft.klein.isEmpty && item.draft.vinted.isEmpty
        HStack {
          Image(systemName: "arrow.right.circle.fill").foregroundStyle(accent)
          Text(
            s.tab == 1
              ? "Check sources and set your asking price."
              : empty
                ? "Add optional notes, then generate both German listings."
                : "Review condition and answer questions in your notes. Regenerate if needed.")
          Spacer()
          if s.tab == 1 {
            Button("Prepare to publish →") { s.tab = 4 }.buttonStyle(.borderedProminent)
          } else if !empty {
            Button("Review price →") { s.tab = 1 }.buttonStyle(.borderedProminent)
          }
        }.padding(12).background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          switch s.tab {
          case 4: Publish(item: $item, platform: $platform)
          case 1: prices
          case 2: replies
          case 3: sale
          default: listing
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(2)
      }.id(s.tab)
    }.padding(22).textFieldStyle(.roundedBorder)
      .confirmationDialog(
        "Replace both listing texts, title and research using photos and notes?",
        isPresented: $replace
      ) {
        Button("Regenerate") { generate() }
      }
      .sheet(isPresented: Binding(get: { preview != nil }, set: { if !$0 { preview = nil } })) {
        if let key = preview, let image = NSImage(contentsOf: s.root.appending(path: key + ".jpg"))
        {
          VStack {
            Image(nsImage: image).resizable().scaledToFit().frame(width: 650, height: 480)
            HStack {
              Button("Make cover") {
                if let i = item.photos.firstIndex(of: key) {
                  item.photos.move(fromOffsets: IndexSet(integer: i), toOffset: 0)
                }
                preview = nil
              }
              .disabled(s.photoLocked(item.id))
              Button("Move to new item") {
                s.separatePhoto(key, from: item.id)
                preview = nil
              }.disabled(item.photos.count < 2 || s.photoLocked(item.id))
              Menu(item.photos.count == 1 ? "Copy photo to…" : "Move photo to…") {
                ForEach(
                  s.library.items.filter {
                    $0.id != item.id && $0.sold == nil && !s.photoLocked($0.id)
                  }
                ) { target in
                  Button(s.groupLabel(target)) {
                    guard let n = s.library.items.firstIndex(where: { $0.id == target.id }) else {
                      return
                    }
                    if item.photos.count == 1 {
                      let copy = UUID().uuidString
                      do {
                        for suffix in [".jpg", "-ai.jpg", "-thumb.jpg"] {
                          try FileManager.default.copyItem(
                            at: s.root.appending(path: key + suffix),
                            to: s.root.appending(path: copy + suffix))
                        }
                        s.library.items[n].photos.append(copy)
                      } catch { s.error = error.localizedDescription }
                    } else {
                      s.library.items[n].photos.append(key)
                    }
                    if item.photos.count > 1 { item.photos.removeAll { $0 == key } }
                    preview = nil
                  }
                }
              }.fixedSize().disabled(s.photoLocked(item.id))
              Button("Done") { preview = nil }.keyboardShortcut(.defaultAction)
            }
          }.padding()
        }
      }
  }
  func generate() {
    let id = item.id
    s.requestDrafts([id])
  }
  @ViewBuilder var listing: some View {
    ScrollView(.horizontal) {
      HStack {
        ForEach(item.photos, id: \.self) { key in
          Button {
            preview = key
          } label: {
            Photo(key: key, size: 112).overlay(alignment: .bottomLeading) {
              if item.photos.first == key {
                Text("Cover").font(.caption.bold()).padding(5).background(accent, in: Capsule())
                  .foregroundStyle(.white).padding(6)
              }
            }
          }.buttonStyle(.plain)
        }
        Button {
          s.choose(add: true)
        } label: {
          Image(systemName: "plus").frame(width: 62, height: 100)
        }.disabled(s.reserved.contains(item.id))
      }
    }
    HStack {
      Text("Click a photo to inspect or move it. Regenerate after changing photos.").font(.caption)
        .foregroundStyle(.secondary)
      Spacer()
      if item.photos.count > 1 && item.status == "Draft" {
        Button("Split into items…") { regroup = true }.disabled(s.reserved.contains(item.id))
          .confirmationDialog(
            "Split these photos?", isPresented: $regroup, titleVisibility: .visible
          ) {
            Button("Group & draft with AI") { s.regroup(item, mode: .automatic) }
            Button("One item per photo") { s.regroup(item, mode: .separate) }
          } message: {
            Text(
              "Existing notes, price and text stay with the first item. Check them after splitting. AI generates listings for empty drafts."
            )
          }
      }
    }
    HStack {
      Text("Condition & context").font(.headline)
      Spacer()
      Button(
        item.draft.klein.isEmpty ? (research ? "Research & write" : "Write listings") : "Regenerate"
      ) {
        if item.draft.klein.isEmpty && item.draft.vinted.isEmpty && item.draft.title.isEmpty {
          generate()
        } else {
          replace = true
        }
      }.buttonStyle(.borderedProminent).disabled(s.reserved.contains(item.id))
    }
    if !item.draft.issues.isEmpty {
      Text(item.draft.issues).foregroundStyle(.orange).textSelection(.enabled)
    }
    if !item.draft.questions.isEmpty { Text(item.draft.questions).textSelection(.enabled) }
    TextField(
      "Add notes or answers here, then generate. Mention flaws and what you tested.",
      text: $item.notes, axis: .vertical
    ).lineLimit(3...10)
    HStack {
      Picker("", selection: $platform) {
        Text("Kleinanzeigen").tag(0)
        Text("Vinted").tag(1)
      }.labelsHidden().pickerStyle(.segmented).frame(width: 230)
      Spacer()
      Button(item.price.isEmpty ? "Set price" : "\(item.price) €") { s.tab = 1 }
      CopyButton(value: item.draft.listing(kleinanzeigen: platform == 0))
    }
    TextField(
      "German listing", text: platform == 0 ? $item.draft.klein : $item.draft.vinted,
      axis: .vertical
    ).lineLimit(9...30)
    if !item.draft.listing(kleinanzeigen: platform == 0).isEmpty {
      VStack(alignment: .leading, spacing: 5) {
        Label("Private sale · Included when copying or exporting", systemImage: "checkmark.circle")
          .font(.caption.bold()).foregroundStyle(accent)
        Text(Draft.privateSaleNotice).font(.callout).textSelection(.enabled)
      }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(
        accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }
    HStack {
      Link(
        "Open marketplace ↗",
        destination: URL(
          string: platform == 0 ? "https://www.kleinanzeigen.de/" : "https://www.vinted.de/")!)
      Spacer()
      Text("Check condition and photos before posting.").font(.caption).foregroundStyle(.secondary)
    }
  }
  @ViewBuilder var prices: some View {
    HStack {
      Text(
        research
          ? "Price research · " + Provider.selected("priceProvider").rawValue
          : "Price research is off"
      ).font(.headline)
      Spacer()
      Button("Refresh prices") { s.refreshPrice(item.id) }
        .disabled(!research || item.draft.title.isEmpty || s.reserved.contains(item.id))
        .help("Search using this title. Keep the listing text and asking price.")
    }
    HStack {
      LabeledContent("Asking €") { TextField("Amount", text: $item.price) }
      LabeledContent("Private minimum €") { TextField("Optional", text: $item.minimum) }
    }
    let p = item.draft.recommended
    if p > 0 {
      Text("Suggested prices").font(.title2.bold())
      HStack {
        ForEach([85, 100, 115], id: \.self) { percent in
          let amount = Int((Double(p) * Double(percent) / 100).rounded())
          Button {
            item.price = String(amount)
          } label: {
            VStack {
              Text(percent == 85 ? "Quick sale" : percent == 100 ? "Recommended" : "Patient")
              Text("\(amount) €").font(.title.bold())
            }.frame(maxWidth: .infinity).padding(14)
          }
        }
      }
      Text("Quick and patient options use ±15% of the recommendation.").font(.caption)
    } else {
      Text("No supported price yet. Check the model and add details to your notes.")
        .foregroundStyle(.secondary)
    }
    Text(item.draft.rationale).textSelection(.enabled)
    ForEach(item.draft.offers, id: \.url) { offer in
      Divider()
      if let link = offer.link {
        HStack {
          Link(offer.label, destination: link)
          Spacer()
          Text(offer.sold ? "Reported sold" : "Asking")
          Text("\(offer.price, specifier:"%.2f") €").bold()
        }
        Text(link.host ?? "").font(.caption).foregroundStyle(.secondary)
      }
    }
    Text("AI research can be wrong. Check the linked offers.").foregroundStyle(.secondary)
  }
  @ViewBuilder var replies: some View {
    Text("Buyer message").font(.headline)
    TextField("Paste a question or conversation", text: $item.incoming, axis: .vertical).lineLimit(
      4...12)
    HStack {
      Button("Draft reply") { s.respond() }.disabled(
        item.incoming.isEmpty || s.reserved.contains(item.id)
      ).buttonStyle(
        .borderedProminent)
      Button("Use screenshot…") { s.choose(chat: true) }.disabled(s.reserved.contains(item.id))
    }
    Text(
      "Crop personal details first. The selected reply provider receives the screenshot and saved conversation."
    )
    .font(.caption)
    TextField("German reply", text: $item.answer, axis: .vertical).lineLimit(4...12)
    HStack {
      CopyButton(value: item.answer)
      Button("Save as sent") {
        item.messages.append(Message(buyer: item.incoming, reply: item.answer))
        item.incoming = ""
        item.answer = ""
      }.disabled(item.answer.isEmpty)
    }
    DisclosureGroup("Reply preferences for all items") {
      TextField("Preferences", text: $s.library.rules, axis: .vertical).lineLimit(3...8)
    }
    if !item.messages.isEmpty {
      Text("Saved conversation").font(.headline)
      ForEach(item.messages.reversed()) { m in
        Text(m.buyer).bold()
        Text(m.reply)
        Divider()
      }
      Button("Clear conversation") { item.messages = [] }
    }
  }
  @ViewBuilder var sale: some View {
    Text("Published on").font(.headline)
    Toggle("Kleinanzeigen", isOn: $item.onKlein)
    Toggle("Vinted", isOn: $item.onVinted)
    if let date = item.listed {
      Text("First listed \(date.formatted(date:.abbreviated,time:.omitted))")
    }
    Divider()
    TextField("Final price €", text: $item.finalPrice)
    Picker("Sold via", selection: $item.soldVia) {
      ForEach(["", "Kleinanzeigen", "Vinted", "Other"], id: \.self) {
        Text($0.isEmpty ? "Choose…" : $0)
      }
    }
    Button(item.sold == nil ? "Mark sold" : "Undo sale") {
      item.sold = item.sold == nil ? Date() : nil
    }
    .disabled(
      item.sold == nil
        && (item.soldVia.isEmpty
          || (Double(item.finalPrice.replacingOccurrences(of: ",", with: ".")) ?? -1) < 0)
    )
    if let sold = item.sold {
      if let date = item.listed {
        Text(
          "Sold after \(Calendar.current.dateComponents([.day],from:date,to:sold).day ?? 0) days")
      }
      if item.onKlein || item.onVinted {
        Text("Remove active listings from the marketplaces, then uncheck them above.")
          .foregroundStyle(.orange)
      }
    }
    Color.clear.frame(height: 1).onChange(of: item.onKlein || item.onVinted, initial: true) {
      _, active in
      if active && item.listed == nil { item.listed = Date() }
    }
  }
}
