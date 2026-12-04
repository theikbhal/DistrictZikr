import SwiftUI
import WebKit

struct WebView: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> WKWebView { let w = WKWebView(); w.load(URLRequest(url: url)); return w }
    func updateNSView(_ v: WKWebView, context: Context) {}
}

func enc(_ s: String) -> String {
    s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s
}

struct StatsBar: View {
    @EnvironmentObject var s: Store
    func chip(_ t: String, _ icon: String) -> some View {
        Label(t, systemImage: icon).padding(.horizontal, 10).padding(.vertical, 5)
            .background(.quaternary, in: Capsule())
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                chip("Level \(s.level)  (\(s.total)/\(s.nextLevelAt))", "star.fill")
                chip("\(s.coins) coins", "bitcoinsign.circle.fill")
                chip("\(s.reachedCount)/\(Districts.all.count) reached", "mappin.circle.fill")
            }
            ProgressView(value: min(Double(s.todayCount) / Double(max(s.dailyGoal, 1)), 1)) {
                Text("⚡ Energy today: \(s.todayCount)/\(s.dailyGoal)").font(.caption)
            }
            HStack(spacing: 16) {
                Text("🔥 Daily \(s.streak(.day, 1))d")
                Text("📅 Weekly \(s.streak(.weekOfYear, s.weeklyTarget))w (best week \(s.bestWeek))")
                Text("🗓 Monthly \(s.streak(.month, s.monthlyMin))m")
            }.font(.callout)
            if !s.badges.isEmpty { Text("Badges: " + s.badges.joined(separator: "  ")).font(.caption) }
            DisclosureGroup("Targets") {
                Stepper("Daily goal: \(s.dailyGoal)", value: $s.dailyGoal, in: 10...5000, step: 10)
                Stepper("Weekly target (best): \(s.weeklyTarget)", value: $s.weeklyTarget, in: 100...50000, step: 100)
                Stepper("Monthly minimum: \(s.monthlyMin)", value: $s.monthlyMin, in: 100...200000, step: 500)
            }.font(.caption)
        }
        .padding().background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct Bead: View {
    let id: String
    @EnvironmentObject var s: Store
    @State private var lit = false
    var body: some View {
        Circle().fill(lit ? Color.green : Color.gray.opacity(0.25))
            .frame(width: 34, height: 34)
            .onHover { h in
                lit = h
                if h { s.hit(id) }   // hover = count, no click
            }
    }
}

struct ZikrView: View {
    let id: String
    let count: Int
    var body: some View {
        VStack(spacing: 10) {
            Text("الله").font(.system(size: 72))
            Text("\(count)").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(40)), count: 11), spacing: 6) {
                ForEach(0..<33, id: \.self) { _ in Bead(id: id) }
            }
            Text("Move your pointer over the beads — every touch counts. No click needed.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding()
        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct DetailView: View {
    let d: District
    @EnvironmentObject var s: Store
    @State private var showMap = false
    @State private var newTodo = ""

    var body: some View {
        let b = s.binding(d.id)
        let q = enc("\(d.name) district \(d.state)")
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading) {
                    Text(d.name).font(.largeTitle.bold())
                    Text(d.state).foregroundStyle(.secondary)
                }
                StatsBar()
                ZikrView(id: d.id, count: b.wrappedValue.count)

                GroupBox("Mission") {
                    VStack(alignment: .leading) {
                        Toggle("This district has its person (reached)", isOn: b.reached)
                        TextField("Person responsible for this district", text: b.person)
                    }.padding(4)
                }

                DisclosureGroup("District facts") {
                    VStack(alignment: .leading) {
                        TextField("Mandals / blocks count", text: b.mandals)
                        TextField("Population", text: b.population)
                        TextField("Literacy %", text: b.literacy)
                        TextField("Famous for", text: b.famous)
                        TextField("Custom Google Maps link (optional)", text: b.mapURL)
                        TextField("District map photo link (optional)", text: b.photoURL)
                    }.textFieldStyle(.roundedBorder).padding(.top, 6)
                }

                HStack {
                    Button("Open in Google Maps") {
                        let custom = b.wrappedValue.mapURL
                        if let u = URL(string: custom.isEmpty ? "https://www.google.com/maps/search/?api=1&query=\(q)" : custom) { NSWorkspace.shared.open(u) }
                    }
                    Button("Map images") {
                        if let u = URL(string: "https://www.google.com/search?tbm=isch&q=\(q)+map") { NSWorkspace.shared.open(u) }
                    }
                    Toggle("Embed map", isOn: $showMap).toggleStyle(.button)
                }
                if showMap, let u = URL(string: "https://maps.google.com/maps?q=\(q)&output=embed") {
                    WebView(url: u).id(d.id).frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                if let u = URL(string: b.wrappedValue.photoURL), !b.wrappedValue.photoURL.isEmpty {
                    AsyncImage(url: u) { $0.resizable().scaledToFit() } placeholder: { ProgressView() }
                        .frame(maxHeight: 300)
                }

                GroupBox("Notes (high level)") {
                    TextEditor(text: b.notes).frame(height: 110).font(.body)
                }

                GroupBox("Todos") {
                    VStack(alignment: .leading) {
                        ForEach(b.todos) { $t in
                            HStack {
                                Toggle("", isOn: $t.done).labelsHidden()
                                TextField("", text: $t.text).textFieldStyle(.plain)
                                Button { b.wrappedValue.todos.removeAll { $0.id == t.id } } label: { Image(systemName: "trash") }
                                    .buttonStyle(.borderless)
                            }
                        }
                        TextField("Add todo, press return", text: $newTodo).onSubmit {
                            let t = newTodo.trimmingCharacters(in: .whitespaces)
                            if !t.isEmpty { b.wrappedValue.todos.append(Todo(text: t)); newTodo = "" }
                        }
                    }.padding(4)
                }
            }.padding(24)
        }
        .navigationTitle(d.name)
    }
}

struct HelpView: View {
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How to use").font(.title.bold())
            Group {
                Text("• Search any district at the top-left; pick one.")
                Text("• Zikr: move the pointer over the green beads. Each touch counts 1 (no clicking).")
                Text("• Streaks: daily = any zikr that day · weekly = reach your weekly target (best) · monthly = reach your monthly minimum. Change targets under “Targets”.")
                Text("• Energy fills as you reach today's goal. Coins, levels and badges grow from zikr, finished todos and reached districts.")
                Text("• Notes, todos, facts (mandals, population, literacy, famous for) and links are saved per district.")
                Text("• Maps: open Google Maps, or toggle the embedded map. Paste your own photo link to embed a district map image.")
                Text("• Hover list: switch the toolbar toggle to “Hover list” to see district + state rows; hover a row to count.")
                Text("• Export: toolbar → Export as JSON or CSV.")
            }
            Text("Why").font(.title2.bold()).padding(.top)
            Text("To remember every district's name, and to hold each one in dua — so that one day every district has one person serving it with no product, service or money agenda: help, deen, and good for all.")
            HStack { Spacer(); Button("Close") { dismiss() }.keyboardShortcut(.defaultAction) }
        }.padding(24).frame(width: 520)
    }
}

struct HoverRow: View {
    let d: District
    @EnvironmentObject var s: Store
    @State private var lit = false
    var body: some View {
        HStack {
            Text(d.name).fontWeight(.semibold)
            Text(d.state).foregroundStyle(.secondary)
            Spacer()
            Text("\(s.info[d.id]?.count ?? 0)").monospacedDigit().font(.title3.bold())
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(lit ? Color.green.opacity(0.35) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .onHover { h in
            lit = h
            if h { s.hit(d.id) }   // hover over the row = +1
        }
    }
}

struct HoverListView: View {
    let items: [District]
    var body: some View {
        VStack(spacing: 0) {
            StatsBar().padding([.horizontal, .top])
            Text("Hover over a district row to count — no click needed. Careful: scrolling under a still pointer also counts.")
                .font(.caption).foregroundStyle(.secondary).padding(8)
            ScrollView {
                LazyVStack(spacing: 2) { ForEach(items) { HoverRow(d: $0) } }.padding(.horizontal)
            }
        }
    }
}

enum ViewMode: String, CaseIterable { case detail = "Districts", hover = "Hover list" }

struct ContentView: View {
    @EnvironmentObject var s: Store
    @State private var sel: String?
    @State private var q = ""
    @State private var help = false
    @State private var mode: ViewMode = .detail

    var filtered: [District] {
        q.isEmpty ? Districts.all : Districts.all.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.state.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        Group {
            if mode == .hover {
                NavigationStack {
                    HoverListView(items: filtered)
                        .searchable(text: $q, prompt: "Search districts or states")
                        .navigationTitle("Hover list")
                }
            } else {
                NavigationSplitView {
                    List(filtered, selection: $sel) { Text($0.name) }
                        .searchable(text: $q, placement: .sidebar, prompt: "Search districts")
                        .navigationSplitViewColumnWidth(min: 200, ideal: 250)
                } detail: {
                    if let id = sel, let d = Districts.all.first(where: { $0.id == id }) {
                        DetailView(d: d).id(id)
                    } else {
                        VStack(spacing: 14) {
                            Text("الله").font(.system(size: 80))
                            Text("\(Districts.all.count) districts of India").font(.title)
                            Text("One person in every district — help, deen, goodness, without product or money agenda.")
                                .foregroundStyle(.secondary).multilineTextAlignment(.center)
                            StatsBar().frame(maxWidth: 560)
                        }.padding(40)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Picker("View", selection: $mode) {
                    ForEach(ViewMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Menu("Export") {
                    Button("JSON") { s.exportJSON() }
                    Button("CSV") { s.exportCSV() }
                }
                Button { help = true } label: { Label("How to use", systemImage: "questionmark.circle") }
            }
        }
        .sheet(isPresented: $help) { HelpView() }
    }
}
