import Foundation

// Record-integrity rules (2.1). Pure and offline so they run in the portable test suite.
// The goal: what a person logged stays what they logged, whatever later happens to the
// catalog, their plan, their preferences or their device settings.

/// Stable `yyyy-MM-dd` keys for per-day records.
///
/// Keys are always Gregorian with ASCII digits, in the device's current time zone, so they do not
/// change when a person switches calendar, language or numbering system in Settings.
enum DayKey {
    static func calendar(_ zone: TimeZone = .current) -> Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c
    }
    static func make(_ date: Date, zone: TimeZone = .current) -> String {
        let p = calendar(zone).dateComponents([.year, .month, .day], from: date)
        func pad(_ value: Int, _ width: Int) -> String { let s = String(value); return String(repeating: "0", count: max(0, width - s.count)) + s }
        return pad(p.year ?? 0, 4) + "-" + pad(p.month ?? 0, 2) + "-" + pad(p.day ?? 0, 2)
    }
    /// Year, month and day of a well-formed key; nil for anything else.
    static func parts(_ key: String) -> (year: Int, month: Int, day: Int)? {
        let pieces = key.split(separator: "-", omittingEmptySubsequences: false)
        guard pieces.count == 3, pieces[0].count == 4, pieces[1].count == 2, pieces[2].count == 2,
              pieces.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let y = Int(pieces[0]), let m = Int(pieces[1]), let d = Int(pieces[2]),
              (1...9999).contains(y), (1...12).contains(m), (1...31).contains(d) else { return nil }
        return (y, m, d)
    }
    static func valid(_ key: String) -> Bool { weekday(key) != nil }
    /// Weekday (1 = Sunday … 7 = Saturday) of a key; nil when the key is not a real calendar day.
    static func weekday(_ key: String) -> Int? {
        guard let p = parts(key) else { return nil }
        let c = calendar(TimeZone(secondsFromGMT: 0) ?? .current)
        guard let date = c.date(from: DateComponents(year: p.year, month: p.month, day: p.day)) else { return nil }
        let back = c.dateComponents([.year, .month, .day, .weekday], from: date)
        guard back.year == p.year, back.month == p.month, back.day == p.day else { return nil }
        return back.weekday
    }
}

extension MealPlanner {
    /// The built-in meals planned for one day, before personal recipes and logged snapshots are applied.
    ///
    /// Dietary preferences are enforced on every path, including days with no generated plan and saved
    /// plans made before the preferences changed. A slot with no permitted built-in meal is left out —
    /// it is never filled with a meal the person excluded. See `missingSlots`.
    static func planned(_ data: AppData, key: String, weekday: Int) -> [Meal] {
        let prefs = data.foodPreferences ?? FoodPreferences()
        let saved = data.mealPlans?[key]
        return Plan.slots.compactMap { slot in
            if let original = saved?.compactMap({ id in library.first { $0.id == id && $0.slot == slot } }).first, prefs.permits(original) { return original }
            // Without a generated plan keep the familiar starter rotation; widen to the full library only when preferences rule all of it out.
            var choices = saved == nil ? Plan.meals.filter { $0.slot == slot && prefs.permits($0) } : []
            if choices.isEmpty { choices = options(slot, prefs) }
            guard !choices.isEmpty else { return nil }
            let n = choices.count
            let offset = max(0, data.swaps[key + slot, default: 0]) % n
            return choices[(((weekday % n) + n) % n + offset) % n]
        }
    }
    /// Slots for which no built-in meal satisfies the person's preferences. Show these explicitly.
    static func missingSlots(_ meals: [Meal]) -> [String] { Plan.slots.filter { slot in !meals.contains { $0.slot == slot } } }
}

/// Logged meals are stored as snapshots, so history cannot be rewritten by a later change.
enum MealLog {
    static let maxPerDay = 60
    /// Meals to show and total for one day. Wherever something was logged, the snapshot of what was
    /// eaten replaces the plan for that slot; other slots show the current plan.
    static func day(planned: [Meal], logged: Set<String>, snapshots: [String:Meal]) -> [Meal] {
        var recorded: [Meal] = logged.sorted().compactMap { id in
            snapshots[id] ?? planned.first { $0.id == id } ?? MealPlanner.library.first { $0.id == id }
        }
        // A logged id can only be shown once, and unknown slots are kept rather than dropped.
        var seen = Set<String>(); recorded = recorded.filter { seen.insert($0.id).inserted }
        let known = Plan.slots.flatMap { slot -> [Meal] in
            let eaten = recorded.filter { $0.slot == slot }
            if !eaten.isEmpty { return eaten }
            return planned.first { $0.slot == slot }.map { [$0] } ?? []
        }
        return known + recorded.filter { !Plan.slots.contains($0.slot) }
    }
    /// Log or unlog a meal. Logging stores the meal exactly as shown; unlogging discards that snapshot.
    static func toggle(_ data: inout AppData, meal: Meal, key: String) {
        if data.meals[key, default: []].contains(meal.id) {
            data.meals[key]?.remove(meal.id)
            if data.meals[key]?.isEmpty == true { data.meals.removeValue(forKey: key) }
            data.mealSnapshots?[key]?.removeValue(forKey: meal.id)
            if data.mealSnapshots?[key]?.isEmpty == true { data.mealSnapshots?.removeValue(forKey: key) }
        } else {
            guard data.meals[key, default: []].count < maxPerDay else { return }
            data.meals[key, default: []].insert(meal.id)
            var all = data.mealSnapshots ?? [:]; all[key, default: [:]][meal.id] = meal; data.mealSnapshots = all
        }
    }
    /// Replace a planned meal with the next permitted option. A logged meal is never changed.
    /// Returns false when nothing could be changed.
    @discardableResult static func swap(_ data: inout AppData, meal: Meal, key: String) -> Bool {
        guard !(data.meals[key]?.contains(meal.id) ?? false) else { return false }
        if meal.customID != nil {
            guard data.recipeSelections?[key]?[meal.slot] != nil else { return false }
            data.recipeSelections?[key]?.removeValue(forKey: meal.slot); return true
        }
        if var ids = data.mealPlans?[key] {
            let options = MealPlanner.options(meal.slot, data.foodPreferences ?? FoodPreferences())
            guard !options.isEmpty, let j = ids.firstIndex(where: { id in MealPlanner.library.contains { $0.id == id && $0.slot == meal.slot } }) else { return false }
            // The meal on screen may be a stand-in for a saved choice the person has since excluded.
            let next = options[((options.firstIndex(of: meal) ?? -1) + 1) % options.count]
            guard next.id != ids[j], !ids.enumerated().contains(where: { $0.offset != j && $0.element == next.id }) else { return false }
            ids[j] = next.id; data.mealPlans?[key] = ids; return true
        }
        data.swaps[key + meal.slot] = (max(0, data.swaps[key + meal.slot, default: 0]) + 1) % 100_000
        return true
    }
    /// The full day list for a key: plan, then personal recipe selections, then logged snapshots.
    static func resolved(_ data: AppData, key: String, weekday: Int) -> [Meal] {
        let planned = RecipeRules.merged(MealPlanner.planned(data, key: key, weekday: weekday), data.recipeSelections?[key] ?? [:])
        return day(planned: planned, logged: data.meals[key] ?? [], snapshots: data.mealSnapshots?[key] ?? [:])
    }
    /// One-time upgrade for records made before snapshots existed: freeze every logged meal as it resolved
    /// under the original (2.0) rules, so tightening preference handling cannot alter past totals.
    /// Ids that cannot be resolved are left as they are; nothing is deleted.
    static func migrate(_ original: AppData) -> AppData {
        var data = original
        var all = data.mealSnapshots ?? [:]
        for (key, ids) in original.meals where !ids.isEmpty {
            // Days this version could not have written (odd keys, oversized days) stay as plain ids; they still resolve by name.
            guard let weekday = DayKey.weekday(key), ids.count <= maxPerDay else { continue }
            let missing = ids.filter { all[key]?[$0] == nil }
            guard !missing.isEmpty else { continue }
            let legacy = legacyDay(original, key: key, weekday: weekday)
            for id in missing {
                if let meal = legacy.first(where: { $0.id == id }) ?? MealPlanner.library.first(where: { $0.id == id }) { all[key, default: [:]][id] = meal }
            }
        }
        if !all.isEmpty || data.mealSnapshots != nil { data.mealSnapshots = all }
        return data
    }
    /// The 2.0 day list, kept only so `migrate` can freeze old logs exactly as 2.0 displayed them.
    static func legacyDay(_ data: AppData, key: String, weekday: Int) -> [Meal] {
        let saved = data.mealPlans?[key]
        let base: [Meal] = Plan.slots.compactMap { slot in
            let choices = saved == nil ? Plan.meals.filter { $0.slot == slot } : MealPlanner.options(slot, data.foodPreferences ?? FoodPreferences())
            if let original = saved?.compactMap({ id in MealPlanner.library.first { $0.id == id && $0.slot == slot } }).first { return original }
            guard !choices.isEmpty else { return nil }
            let offset = max(0, data.swaps[key + slot, default: 0])
            return choices[(weekday + offset % choices.count) % choices.count]
        }
        return RecipeRules.merged(base, data.recipeSelections?[key] ?? [:])
    }
    static func validSnapshots(_ all: [String:[String:Meal]]) -> Bool {
        all.allSatisfy { key, day in
            DayKey.valid(key) && day.count <= maxPerDay && day.allSatisfy { id, meal in
                id == meal.id && !meal.name.isEmpty && meal.name.count <= 200 && !meal.slot.isEmpty && meal.slot.count <= 60
                    && (0...10000).contains(meal.calories) && (0...500).contains(meal.protein)
                    && meal.ingredients.count <= 1000 && meal.ingredients.joined().count <= 100000 && meal.method.count <= 30000
                    && (meal.customID.map { $0.count <= 100 } ?? true) && (meal.nutrition?.valid ?? true)
            }
        }
    }
}

/// The numeric ranges Olympus can save. Entry points clamp to these so a typo can never make the saved file unloadable.
enum Limits {
    static let maxLoad = 100_000.0
    static let maxReps = 600
    static let maxSessionSeconds = 86_400
    static let maxEnergy = 100_000.0
    static let maxName = 200
    static let maxFoodsPerDay = 200
    static let maxSavedFoods = 500
    /// A name as it is saved: trimmed, and cut to a length that can always be shown and stored.
    static func name(_ text: String) -> String { String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxName)) }
    /// A usable load, or nil when the number is not finite.
    static func load(_ value: Double) -> Double? { value.isFinite ? min(maxLoad, max(0, value)) : nil }
    static func set(_ s: LiftSet) -> LiftSet? {
        guard let weight = load(s.weight) else { return nil }
        var copy = s; copy.weight = weight; copy.reps = min(maxReps, max(0, s.reps)); copy.reserve = min(5, max(0, s.reserve)); return copy
    }
}

/// Which earlier performances may be compared with an exercise as it is prescribed now.
enum ExerciseHistory {
    /// The same name recorded in a different load convention (for example "lbs / hand" versus "total lbs")
    /// is a different measurement and is never used to prefill or progress a load.
    static func comparable(_ log: ExerciseLog, to e: Exercise) -> Bool {
        log.historyKey == e.key && log.excludeFromProgression != true && (log.unit == nil || log.unit == e.unit)
    }
    static func previous(_ logs: [ExerciseLog], for e: Exercise) -> [LiftSet]? { logs.last { comparable($0, to: e) }?.sets }
    static func comparableLogs(_ logs: [ExerciseLog], for e: Exercise) -> [ExerciseLog] { logs.filter { comparable($0, to: e) } }

    /// One entry per exercise that has history, titled with the name it was most recently logged under.
    struct Title: Identifiable, Hashable { let key: String; let name: String; var id: String { key } }
    static func titles(_ logs: [ExerciseLog]) -> [Title] {
        var latest: [String:(date: Date, name: String)] = [:]
        for log in logs { let k = log.historyKey; if latest[k].map({ log.date >= $0.date }) ?? true { latest[k] = (log.date, log.exercise) } }
        return latest.map { Title(key: $0.key, name: $0.value.name) }.sorted { ($0.name.lowercased(), $0.key) < ($1.name.lowercased(), $1.key) }
    }
}

/// What the Progress chart plots for one exercise.
enum ProgressSeries {
    struct Series { let points: [(date: Date, value: Double)]; let usesReps: Bool }
    /// Highest completed load per session. For an exercise that has never been loaded (push-ups, planks),
    /// a load of zero says nothing, so the most repetitions or seconds in one completed set is used instead.
    static func make(_ logs: [ExerciseLog], exercise: String) -> Series { make(logs, key: Exercise.nameKey(exercise)) }
    static func make(_ logs: [ExerciseLog], key: String) -> Series {
        let own = logs.filter { $0.historyKey == key }
        let loads = own.compactMap { log in log.sets.filter(\.done).map(\.weight).max().map { (date: log.date, value: $0) } }
        if loads.contains(where: { $0.value > 0 }) { return Series(points: loads, usesReps: false) }
        let reps = own.compactMap { log in log.sets.filter(\.done).map(\.reps).max().map { (date: log.date, value: Double($0)) } }
        return Series(points: reps, usesReps: true)
    }
}

/// The heaviest completed set in each repetition range, for one exercise.
enum PersonalBests {
    struct Best: Equatable, Identifiable { let range: String; let weight: Double; let reps: Int; let date: Date; var id: String { range } }
    static let ranges: [(name: String, reps: ClosedRange<Int>)] = [("1–5 reps", 1...5), ("6–10 reps", 6...10), ("11–15 reps", 11...15), ("16+ reps", 16...Limits.maxReps)]
    /// Only sets recorded in the same load convention as the most recent session are compared, so "lbs / hand"
    /// is never ranked against "total lbs". Sets excluded from progression (for example an adjusted easy day) still
    /// count: they were really lifted. An exercise that has never been loaded has no bests by weight.
    static func make(_ logs: [ExerciseLog], key: String) -> [Best] {
        let own = logs.filter { $0.historyKey == key }
        guard let convention = own.max(by: { $0.date < $1.date })?.unit ?? own.compactMap(\.unit).last ?? Optional("") else { return [] }
        let comparable = own.filter { $0.unit == nil || $0.unit == convention || convention.isEmpty }
        return ranges.compactMap { range in
            let sets = comparable.flatMap { log in log.sets.filter { $0.done && $0.weight > 0 && range.reps.contains($0.reps) }.map { (set: $0, date: log.date) } }
            guard let top = sets.max(by: { a, b in (a.set.weight, a.set.reps, b.date) < (b.set.weight, b.set.reps, a.date) }) else { return nil }
            return Best(range: range.name, weight: top.set.weight, reps: top.set.reps, date: top.date)
        }
    }
}

/// A "Confirm set" tap arriving from the Watch.
///
/// Messages can be delivered late or more than once (a reply is lost and the Watch asks again), so the
/// rule is idempotent: confirming a set that is already saved with the same numbers succeeds and changes
/// nothing. Anything that does not match the workout as it is now is rejected rather than guessed at.
enum WatchCommand {
    enum Outcome: Equatable {
        /// Mark this set done. `rest` is the exercise's rest period in seconds.
        case save(exercise: String, set: LiftSet, rest: Int)
        /// This exact set was confirmed earlier; nothing to do.
        case alreadySaved
        case rejected
    }
    static func confirm(_ data: AppData, day: DayPlan?, setID: String?, session: Double?, weight: Double?, reps: Int?) -> Outcome {
        guard let active = data.active, let day, let setID, let session, session == active.date.timeIntervalSince1970,
              let weight, let reps, reps > 0 else { return .rejected }
        // A repeat of a confirmation that already went through.
        if let earlier = active.sets.values.joined().first(where: { $0.id.uuidString == setID }), earlier.done {
            return earlier.weight == weight && earlier.reps == reps ? .alreadySaved : .rejected
        }
        // Otherwise it must be the set the Watch was shown: the next unfinished set, with the numbers unchanged.
        guard let e = day.exercises.first(where: { active.sets[$0.id]?.contains(where: { !$0.done }) == true }),
              var set = active.sets[e.id]?.first(where: { !$0.done }), set.id.uuidString == setID,
              set.weight == weight, set.reps == reps else { return .rejected }
        set.done = true
        set.reserve = 0 // effort is not asked on the wrist; zero in reserve never triggers an automatic increase
        return .save(exercise: e.id, set: set, rest: e.rest)
    }
}
