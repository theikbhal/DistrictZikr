import SwiftUI
import AppKit

struct Todo: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var done = false
}

struct Info: Codable {
    var count = 0
    var reached = false
    var person = ""
    var notes = ""
    var todos: [Todo] = []
    var mandals = ""
    var population = ""
    var literacy = ""
    var famous = ""
    var mapURL = ""
    var photoURL = ""
}

struct Saved: Codable {
    var info: [String: Info]
    var daily: [String: Int]
    var weeklyTarget: Int
    var monthlyMin: Int
    var dailyGoal: Int
}

final class Store: ObservableObject {
    @Published var info: [String: Info] = [:]
    @Published var daily: [String: Int] = [:]
    @Published var weeklyTarget = 700 { didSet { scheduleSave() } }
    @Published var monthlyMin = 3000 { didSet { scheduleSave() } }
    @Published var dailyGoal = 100 { didSet { scheduleSave() } }

    private let url: URL
    private var pending: DispatchWorkItem?
    private let cal = Calendar.current
    static let fmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX"); return f
    }()

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DistrictZikr")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("data.json")
        if let d = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Saved.self, from: d) {
            info = s.info; daily = s.daily
            weeklyTarget = s.weeklyTarget; monthlyMin = s.monthlyMin; dailyGoal = s.dailyGoal
        }
    }

    // MARK: persistence
    func scheduleSave() {
        pending?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.save() }
        pending = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: w)
    }
    func save() {
        let s = Saved(info: info, daily: daily, weeklyTarget: weeklyTarget, monthlyMin: monthlyMin, dailyGoal: dailyGoal)
        if let d = try? JSONEncoder().encode(s) { try? d.write(to: url) }
    }
    func binding(_ id: String) -> Binding<Info> {
        Binding(get: { self.info[id] ?? Info() },
                set: { self.info[id] = $0; self.scheduleSave() })
    }

    // MARK: zikr
    func hit(_ id: String) {
        info[id, default: Info()].count += 1
        daily[Self.fmt.string(from: Date()), default: 0] += 1
        scheduleSave()
    }

    // MARK: stats
    var total: Int { info.values.reduce(0) { $0 + $1.count } }
    var reachedCount: Int { info.values.filter { $0.reached }.count }
    var todosDone: Int { info.values.reduce(0) { $0 + $1.todos.filter { $0.done }.count } }
    var level: Int { Int(sqrt(Double(total) / 100)) + 1 }
    var nextLevelAt: Int { level * level * 100 }
    var coins: Int { total / 10 + todosDone * 5 + reachedCount * 50 }
    var todayCount: Int { daily[Self.fmt.string(from: Date())] ?? 0 }

    var badges: [String] {
        var b: [String] = []
        for (n, t) in [(100, "🌱 Seeker"), (1000, "🌿 Steady"), (10000, "🌳 Devoted"), (100000, "🌟 Lighthouse")] where total >= n { b.append(t) }
        if reachedCount >= 1 { b.append("📍 First District") }
        if reachedCount >= 10 { b.append("🗺 Ten Districts") }
        if reachedCount >= 100 { b.append("🏞 Hundred Districts") }
        if reachedCount >= Districts.all.count { b.append("🕌 Every District") }
        return b
    }

    func total(in comp: Calendar.Component, of date: Date) -> Int {
        guard let iv = cal.dateInterval(of: comp, for: date) else { return 0 }
        return daily.reduce(0) { acc, kv in
            guard let d = Self.fmt.date(from: kv.key), iv.contains(d) else { return acc }
            return acc + kv.value
        }
    }

    /// Consecutive periods meeting `target`; the current (unfinished) period never breaks the streak.
    func streak(_ comp: Calendar.Component, _ target: Int) -> Int {
        var d = Date(), n = 0, first = true
        while n < 2000 {
            if total(in: comp, of: d) >= max(target, 1) { n += 1 } else if !first { break }
            first = false
            guard let p = cal.date(byAdding: comp, value: -1, to: d) else { break }
            d = p
            if let earliest = daily.keys.min(), let e = Self.fmt.date(from: earliest), d < e.addingTimeInterval(-86400 * 31) { break }
            if daily.isEmpty { break }
        }
        return n
    }

    var bestWeek: Int {
        var weeks: [Date: Int] = [:]
        for (k, v) in daily {
            guard let d = Self.fmt.date(from: k), let s = cal.dateInterval(of: .weekOfYear, for: d)?.start else { continue }
            weeks[s, default: 0] += v
        }
        return weeks.values.max() ?? 0
    }

    // MARK: export
    func exportJSON() {
        guard let u = ask("DistrictZikr.json") else { return }
        let s = Saved(info: info, daily: daily, weeklyTarget: weeklyTarget, monthlyMin: monthlyMin, dailyGoal: dailyGoal)
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? e.encode(s).write(to: u)
    }
    func exportCSV() {
        guard let u = ask("DistrictZikr.csv") else { return }
        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        var out = "state,district,zikr_count,reached,person,mandals,population,literacy,famous,notes,todos\n"
        for d in Districts.all {
            let i = info[d.id] ?? Info()
            let todos = i.todos.map { ($0.done ? "[x] " : "[ ] ") + $0.text }.joined(separator: "; ")
            out += [q(d.state), q(d.name), "\(i.count)", i.reached ? "yes" : "no", q(i.person), q(i.mandals),
                    q(i.population), q(i.literacy), q(i.famous), q(i.notes), q(todos)].joined(separator: ",") + "\n"
        }
        try? out.write(to: u, atomically: true, encoding: .utf8)
    }
    private func ask(_ name: String) -> URL? {
        let p = NSSavePanel(); p.nameFieldStringValue = name
        return p.runModal() == .OK ? p.url : nil
    }
}
