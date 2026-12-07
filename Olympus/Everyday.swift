import Foundation

// Small rules behind the everyday screens. Foundation only, so every one of them is covered by the portable tests.

// MARK: - Groceries

struct GroceryItem: Identifiable, Equatable { let id: String; let text: String }

/// Turns a week of recipe ingredient lines into a shopping list with the amounts already added up:
/// seven "1 cup Greek yogurt" become "7 cups Greek yogurt". A line that cannot be read is kept as written.
enum GroceryList {
    struct Parsed: Equatable { var amount: Double?; var unit: String?; var name: String }

    /// Units that read the same for one or many.
    static let fixedUnits: Set<String> = ["tbsp", "tsp", "oz", "lb", "g", "kg", "ml", "l"]
    /// Units that take a plural.
    static let countedUnits: [String: String] = ["cup": "cups", "slice": "slices", "can": "cans", "clove": "cloves", "piece": "pieces", "scoop": "scoops", "handful": "handfuls", "bunch": "bunches", "stick": "sticks", "packet": "packets", "jar": "jars", "bottle": "bottles"]
    /// Words that do not change between one and many.
    static let unchanging: Set<String> = ["asparagus", "hummus", "couscous", "molasses", "citrus", "greens", "oats", "lettuce", "spinach", "rice", "tofu", "fish", "salmon", "bread", "cheese", "milk", "water", "broccoli", "garlic"]
    static let maxAmount = 100_000.0

    static func number(_ token: String) -> Double? {
        let parts = token.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count == 2, let a = Double(parts[0]), let b = Double(parts[1]), b > 0, a >= 0 { return a / b }
        guard parts.count == 1, token.first?.isNumber == true, let v = Double(token) else { return nil }
        return v
    }

    static func parse(_ line: String) -> Parsed {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        var words = text.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        guard let first = words.first, var amount = number(first) else { return Parsed(amount: nil, unit: nil, name: text) }
        words.removeFirst()
        // "1 1/2 cups": a whole number followed by a fraction.
        if let next = words.first, next.contains("/"), let fraction = number(next), amount == amount.rounded(), fraction < 1 { amount += fraction; words.removeFirst() }
        guard amount.isFinite, amount > 0, amount <= maxAmount, !words.isEmpty else { return Parsed(amount: nil, unit: nil, name: text) }
        var unit: String?
        let candidate = words[0].lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if fixedUnits.contains(candidate) { unit = candidate }
        else if countedUnits[candidate] != nil { unit = candidate }
        else if let single = countedUnits.first(where: { $0.value == candidate })?.key { unit = single }
        if unit != nil { words.removeFirst() }
        guard !words.isEmpty else { return Parsed(amount: nil, unit: nil, name: text) }
        return Parsed(amount: amount, unit: unit, name: words.joined(separator: " "))
    }

    static func plural(_ word: String) -> String {
        let w = word.lowercased()
        if unchanging.contains(w) { return word }
        if w == "potato" || w == "tomato" { return word + "es" }
        if w.hasSuffix("s") || w.hasSuffix("x") || w.hasSuffix("ch") || w.hasSuffix("sh") { return word + "es" }
        if w.hasSuffix("y"), w.count > 1, !"aeiou".contains(w[w.index(w.endIndex, offsetBy: -2)]) { return String(word.dropLast()) + "ies" }
        return word + "s"
    }

    static func singular(_ word: String) -> String {
        let w = word.lowercased()
        if unchanging.contains(w) || w.hasSuffix("ss") || w.hasSuffix("us") || w.count < 4 { return word }
        if w == "potatoes" || w == "tomatoes" { return String(word.dropLast(2)) }
        if w.hasSuffix("ies") { return String(word.dropLast(3)) + "y" }
        if w.hasSuffix("ches") || w.hasSuffix("shes") || w.hasSuffix("xes") { return String(word.dropLast(2)) }
        if w.hasSuffix("s") { return String(word.dropLast()) }
        return word
    }

    private static func lastWord(_ name: String, _ change: (String) -> String) -> String {
        var words = name.split(separator: " ").map(String.init)
        guard let last = words.popLast() else { return name }
        return (words + [change(last)]).joined(separator: " ")
    }

    /// 1.5 → "1½", 0.75 → "¾", 2.3 → "2.3".
    static func amount(_ value: Double) -> String {
        let whole = value.rounded(.down), rest = value - whole
        let fractions: [(Double, String)] = [(0.25, "¼"), (1.0 / 3, "⅓"), (0.5, "½"), (2.0 / 3, "⅔"), (0.75, "¾")]
        if rest < 0.02 { return String(Int(whole)) }
        if rest > 0.98 { return String(Int(whole) + 1) }
        if let match = fractions.first(where: { abs($0.0 - rest) < 0.02 }) { return (whole > 0 ? String(Int(whole)) : "") + match.1 }
        return String(format: "%.1f", value)
    }

    static func make(_ ingredients: [String]) -> [GroceryItem] {
        struct Total { var amount = 0.0; var count = 0; var unit: String?; var name: String; var counted: Bool }
        var totals: [String: Total] = [:], order: [String] = []
        for line in ingredients {
            let p = parse(line)
            guard !p.name.isEmpty else { continue }
            // Things counted one by one ("3 eggs", "1 apple") are filed under their singular name.
            let name = p.amount != nil && p.unit == nil ? lastWord(p.name, singular) : p.name
            let key = (p.amount == nil ? "?" : p.unit ?? "") + "|" + name.lowercased()
            if totals[key] == nil { totals[key] = Total(unit: p.unit, name: name, counted: p.amount != nil); order.append(key) }
            totals[key]!.amount += p.amount ?? 0; totals[key]!.count += 1
        }
        return order.compactMap { key -> (String, GroceryItem)? in
            guard let t = totals[key] else { return nil }
            let text: String
            if !t.counted { text = t.count > 1 ? "\(t.name) ×\(t.count)" : t.name }
            else if let unit = t.unit { text = "\(amount(t.amount)) \(fixedUnits.contains(unit) || t.amount <= 1.02 ? unit : countedUnits[unit] ?? unit) \(t.name)" }
            else { text = "\(amount(t.amount)) \(t.amount > 1.02 ? lastWord(t.name, plural) : t.name)" }
            return (t.name.lowercased(), GroceryItem(id: key, text: text))
        }.sorted { ($0.0, $0.1.id) < ($1.0, $1.1.id) }.map(\.1)
    }
}

// MARK: - Effort

/// How a set felt, in plain words. Stored as the same 0–5 "reps left" number the progression rule already uses,
/// so nothing about saved history changes. The exact number can still be edited under "All sets & edits".
enum Effort: String, CaseIterable, Identifiable {
    case easy = "Easy", right = "About right", hard = "Hard"
    var id: String { rawValue }
    init(reserve: Int) { self = reserve >= 4 ? .easy : reserve <= 0 ? .hard : .right }
    var reserve: Int { switch self { case .easy: 4; case .right: 2; case .hard: 0 } }
    var note: String {
        switch self {
        case .easy: "You had plenty left."
        case .right: "You had a few good reps left. Most sets should feel like this."
        case .hard: "You could not have done another good rep. Olympus keeps the weight the same next time."
        }
    }
}

// MARK: - Plain wording

enum DaySummary {
    /// One short line for Today's card: what the session trains, not how to run it.
    static func line(_ day: DayPlan) -> String {
        guard day.minutes > 0 else { return firstSentence(day.note) }
        var muscles: [String] = []
        for e in day.exercises where !e.muscle.isEmpty && !muscles.contains(e.muscle) { muscles.append(e.muscle) }
        var text = muscles.prefix(3).joined(separator: ", ")
        if muscles.count > 3 { text += " and more" }
        if day.cardio > 0 { text = text.isEmpty ? "\(day.cardio) min of cardio" : text + ", then \(day.cardio) min of cardio" }
        return text.isEmpty ? firstSentence(day.note) : text
    }
    static func firstSentence(_ note: String) -> String {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let end = text.firstIndex(where: { $0 == "." || $0 == "!" || $0 == "?" }) else { return text }
        return String(text[...end])
    }
}

enum PlanLabel {
    /// Where a saved program came from, in everyday words. Older saved programs carry the earlier technical labels.
    static func plain(_ origin: String) -> String {
        let o = origin.lowercased()
        if o.contains("apple intelligence") { return "Built with Apple Intelligence and checked by Olympus" }
        if o.contains("equipment-aware") || o.contains("evidence-informed") { return "Built for your goal and equipment" }
        return origin
    }
}

/// Three quick answers to "what can you train with?". The full list stays one tap away.
enum EquipmentPreset: String, CaseIterable, Identifiable {
    case none = "No equipment", dumbbells = "Dumbbells", fullGym = "Full gym"
    var id: String { rawValue }
    var detail: String { switch self { case .none: "Bodyweight exercises only"; case .dumbbells: "A pair or a set of dumbbells"; case .fullGym: "Machines, cables, bars and free weights" } }
    var equipment: Set<Equipment> { switch self { case .none: []; case .dumbbells: [.dumbbells]; case .fullGym: Set(Equipment.allCases) } }
    static func matching(_ selection: Set<Equipment>) -> EquipmentPreset? { allCases.first { $0.equipment == selection } }
}

// MARK: - Workout summary

/// What to show right after "Finish & save": the session that was just recorded and anything in it that beat the
/// person's own earlier record. A first-ever attempt at an exercise is not called a record.
struct WorkoutSummary: Equatable {
    var name: String; var seconds: Int; var completed: Int; var total: Int; var cardio: Int; var energy: Double?; var bests: [String]
    var duration: String { seconds < 60 ? "Under a minute" : seconds < 3600 ? "\(seconds / 60) min" : "\(seconds / 3600) h \(seconds % 3600 / 60) min" }

    static func make(before: AppData, after: AppData) -> WorkoutSummary? {
        guard after.sessions.count == before.sessions.count + 1, let s = after.sessions.last else { return nil }
        var bests: [String] = []
        for log in after.logs.dropFirst(before.logs.count) {
            let earlier = before.logs.filter { $0.historyKey == log.historyKey }
            guard !earlier.isEmpty else { continue }
            let old = PersonalBests.make(before.logs, key: log.historyKey)
            let new = PersonalBests.make(after.logs, key: log.historyKey).filter { b in
                guard b.date == log.date else { return false }
                guard let o = old.first(where: { $0.range == b.range }) else { return true }
                return b.weight > o.weight || (b.weight == o.weight && b.reps > o.reps)
            }
            if let top = new.max(by: { ($0.weight, $0.reps) < ($1.weight, $1.reps) }) {
                bests.append("\(log.exercise): \(top.weight.formatted()) × \(top.reps)")
            } else if !log.sets.contains(where: { $0.done && $0.weight > 0 }), !earlier.contains(where: { $0.sets.contains { $0.done && $0.weight > 0 } }) {
                // Never loaded: the record is the most repetitions (or seconds) in one set.
                let most = log.sets.filter(\.done).map(\.reps).max() ?? 0
                let previous = earlier.flatMap(\.sets).filter(\.done).map(\.reps).max() ?? 0
                if most > previous, previous > 0 { bests.append("\(log.exercise): \(most) in one set") }
            }
        }
        return WorkoutSummary(name: s.name ?? "Workout", seconds: s.duration, completed: s.completed, total: s.total, cardio: s.cardio, energy: s.activeCalories, bests: bests)
    }
}

// MARK: - Body weight (optional)

/// An optional body-weight log. Nothing in Olympus requires it, sets targets from it or comments on it.
enum BodyWeight {
    static let pounds = 44.0...1100.0
    static let maxEntries = 5000
    static let perKG = 2.2046226218

    static func valid(_ e: WeightEntry) -> Bool { e.pounds.isFinite && pounds.contains(e.pounds) }
    static func valid(_ entries: [WeightEntry]) -> Bool { entries.count <= maxEntries && entries.allSatisfy(valid) && Set(entries.map(\.id)).count == entries.count }
    static func toPounds(_ value: Double, kg: Bool) -> Double { kg ? value * perKG : value }
    static func text(_ pounds: Double, kg: Bool) -> String {
        let v = kg ? pounds / perKG : pounds
        return String(format: "%.1f", v).replacingOccurrences(of: ".0", with: "") + (kg ? " kg" : " lb")
    }
    /// The log with this reading added, one reading per day (a second reading the same day replaces the first).
    /// Nil when the reading cannot be real or is dated in the future.
    static func adding(_ value: Double, kg: Bool, on date: Date, to entries: [WeightEntry], now: Date, calendar: Calendar) -> [WeightEntry]? {
        let lb = toPounds(value, kg: kg)
        guard value.isFinite, pounds.contains(lb), date <= now.addingTimeInterval(86_400) else { return nil }
        var result = entries.filter { !calendar.isDate($0.date, inSameDayAs: date) }
        result.append(WeightEntry(date: date, pounds: (lb * 10).rounded() / 10))
        result.sort { $0.date < $1.date }
        guard result.count <= maxEntries else { return nil }
        return result
    }
}

// MARK: - Reminders

struct ReminderRequest: Equatable { let id: String; let weekday: Int; let hour: Int; let minute: Int; let title: String; let body: String }

/// What to ask the system to deliver. Scheduling itself (and the permission prompt) lives in `Notifier`.
enum Reminders {
    static let workoutPrefix = "olympus.workout."
    static let restID = "olympus.rest"
    static let longestRest: TimeInterval = 30 * 60

    static func valid(_ s: ReminderSettings) -> Bool { (0...23).contains(s.hour) && (0...59).contains(s.minute) }

    /// One repeating reminder for each day of the week that has training planned. None when reminders are off.
    static func workouts(days: [DayPlan], settings: ReminderSettings?) -> [ReminderRequest] {
        guard let s = settings, s.workoutReminders, valid(s) else { return [] }
        return days.filter { $0.minutes > 0 && (1...7).contains($0.weekday) }.sorted { $0.weekday < $1.weekday }.map {
            ReminderRequest(id: workoutPrefix + String($0.weekday), weekday: $0.weekday, hour: s.hour, minute: s.minute, title: "Today: \($0.name)", body: "About \($0.minutes) min, whenever suits you.")
        }
    }

    /// The moment to say rest is over, or nil when there is nothing to schedule.
    static func rest(until: Date?, next: String?, settings: ReminderSettings?, now: Date) -> (date: Date, title: String, body: String)? {
        guard let s = settings, s.restAlerts, let until, until > now.addingTimeInterval(1), until.timeIntervalSince(now) <= longestRest else { return nil }
        return (until, "Rest is over", next.map { "Next: \($0)" } ?? "Ready for the next set.")
    }
}
