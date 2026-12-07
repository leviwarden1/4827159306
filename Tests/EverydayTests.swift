import Foundation

/// The small rules behind the everyday screens: grocery totals, effort in plain words, short session lines,
/// the workout summary, the optional body-weight log and reminders.
@MainActor func runEverydayTests() {
    section("grocery totals") {
        func list(_ lines: [String]) -> [String] { GroceryList.make(lines).map(\.text) }
        check(list(Array(repeating: "1 cup Greek yogurt", count: 7)) == ["7 cups Greek yogurt"], "amounts are added up, with the unit in the plural")
        check(list(Array(repeating: "1 apple", count: 8)) == ["8 apples"] && list(["1 large potato", "1 large potato", "1 large potato"]) == ["3 large potatoes"], "things counted one by one are counted and named in the plural")
        check(list(["3/4 cup dry oats", "3/4 cup dry oats"]) == ["1½ cups dry oats"] && list(["1/2 avocado"]) == ["½ avocado"] && list(["1/3 cup granola", "1/3 cup granola"]) == ["⅔ cup granola"], "fractions are added and shown as fractions")
        check(list(["1.5 cups cooked rice", "1 cup cooked rice"]) == ["2½ cups cooked rice"] && list(["8 oz firm tofu", "6 oz firm tofu"]) == ["14 oz firm tofu"], "different amounts of the same food become one line")
        check(list(["1 tbsp olive oil", "1 tsp olive oil"]) == ["1 tbsp olive oil", "1 tsp olive oil"], "different units are never added together")
        check(list(["3 eggs", "1 egg"]) == ["4 eggs"] && list(["2 slices bread", "2 slices whole grain bread"]) == ["2 slices bread", "2 slices whole grain bread"], "singular and plural are the same food; different foods stay apart")
        check(list(["1 1/2 cups milk"]) == ["1½ cups milk"] && list(["1 cup milk"]) == ["1 cup milk"] && list(["1 oz nuts", "1 oz nuts"]) == ["2 oz nuts"], "mixed numbers are read; one stays singular; short units do not change")
        check(list(["salt", "salt", "a pinch of pepper"]) == ["a pinch of pepper", "salt ×2"] && list(["", "   "]).isEmpty, "a line with no amount is kept as written, with a count")
        check(list(["0 cups nothing", "-2 apples", "1/0 cup x", "nan cups y"]).count == 4 && !list(["1e999 cups z"]).contains { $0.contains("inf") }, "amounts that are not real quantities are kept as text, not calculated")
        check(list(["1 banana", "1 apple", "1 cup broccoli"]) == ["1 apple", "1 banana", "1 cup broccoli"], "the list is in alphabetical order by food")
        let ids = GroceryList.make(["1 apple", "1 apple", "1 cup milk"]).map(\.id)
        check(Set(ids).count == ids.count && ids.count == 2, "each line has its own identity for ticking off")
        check(GroceryList.amount(2) == "2" && GroceryList.amount(0.25) == "¼" && GroceryList.amount(2.3) == "2.3" && GroceryList.amount(2.99) == "3", "amounts are written the way a person would")
        // Every built-in meal's ingredients can be totalled.
        let builtIn = (Plan.meals + MealPlanner.library).flatMap(\.ingredients)
        check(!builtIn.isEmpty && builtIn.allSatisfy { GroceryList.parse($0).amount != nil }, "every built-in ingredient has an amount Olympus can add up")
    }

    section("effort in plain words") {
        check(Effort(reserve: 5) == .easy && Effort(reserve: 4) == .easy && Effort(reserve: 3) == .right && Effort(reserve: 1) == .right && Effort(reserve: 0) == .hard && Effort(reserve: -3) == .hard, "every stored value has a plain description")
        check(Effort.allCases.allSatisfy { Effort(reserve: $0.reserve) == $0 && (0...5).contains($0.reserve) }, "each choice is stored as a value that reads back as itself")
        // The plain choices drive progression the same way the numbers did.
        let e = Plan.lateral
        func next(_ effort: Effort) -> Double { Progression.next(exercise: e, previous: (0..<e.sets).map { _ in LiftSet(weight: e.weight, reps: e.high, done: true, reserve: effort.reserve) }) }
        check(next(.easy) == e.weight + e.increment && next(.right) == e.weight + e.increment && next(.hard) == e.weight, "Easy and About right allow the next increase; Hard keeps the weight the same")
        check(LiftSet(weight: 5, reps: 8).reserve == 3 && Effort(reserve: LiftSet(weight: 5, reps: 8).reserve) == .right, "a set nobody rated counts as About right")
    }

    section("plain wording") {
        let push = Plan.days.first { !$0.exercises.isEmpty }!
        let line = DaySummary.line(push)
        check(!line.isEmpty && line.count <= 80 && !line.lowercased().contains("reserve"), "Today's line is short and has no jargon: \(line)")
        let cardioOnly = DayPlan(weekday: 2, name: "Easy run", location: "Outdoors", symbol: "figure.run", minutes: 30, exercises: [], cardio: 30, note: "Keep it conversational. Walk if you need to.")
        check(DaySummary.line(cardioOnly) == "30 min of cardio", "a cardio day says how long")
        let mixed = DayPlan(weekday: 2, name: "Upper", location: "Home", symbol: "dumbbell", minutes: 60, exercises: [Plan.lateral, Plan.incline, Plan.leg, Plan.lateral], cardio: 15, note: "")
        check(DaySummary.line(mixed).hasSuffix(", then 15 min of cardio") && DaySummary.line(mixed).components(separatedBy: Plan.lateral.muscle).count == 2, "muscles are listed once, then the cardio")
        let rest = DayPlan(weekday: 1, name: "Recovery", location: "Home", symbol: "moon", minutes: 0, exercises: [], cardio: 0, note: "Rest or take an easy walk. Sleep matters more than extra work.")
        check(DaySummary.line(rest) == "Rest or take an easy walk.", "a rest day shows the first sentence of its note")
        check(PlanLabel.plain("Evidence-informed equipment-aware planner") == "Built for your goal and equipment" && PlanLabel.plain("Equipment-aware fallback") == "Built for your goal and equipment" && PlanLabel.plain("Apple Intelligence + validated exercise library (3/4 choices)").hasPrefix("Built with Apple Intelligence") && PlanLabel.plain("Saved routine") == "Saved routine", "older technical labels on saved programs read plainly")
        check(PlanLabel.plain(CustomPlanner.build(TrainingPreferences()).origin) == "Built for your goal and equipment", "a newly built program is labelled plainly")
        check(EquipmentPreset.none.equipment.isEmpty && EquipmentPreset.dumbbells.equipment == [.dumbbells] && EquipmentPreset.fullGym.equipment == Set(Equipment.allCases), "the three quick equipment answers")
        check(EquipmentPreset.matching([]) == EquipmentPreset.none && EquipmentPreset.matching([.dumbbells, .bench]) == nil && EquipmentPreset.matching(Set(Equipment.allCases)) == .fullGym, "an exact selection that is not a quick answer is shown as custom")
        check(PrimaryGoal.allCases.allSatisfy { g in !["progressive resistance", "not yet specialized", "cardiovascular", "recomposition"].contains { g.detail.lowercased().contains($0) } && g.detail.count <= 100 }, "goal descriptions are short and plain")
    }

    section("workout summary") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let store = Store(local: LocalFile(url: folder.appendingPathComponent("Olympus/local.json")))
        let day = Plan.days.first { $0.weekday == 3 }!
        let loaded = day.exercises.first { $0.increment > 0 && $0.unit != "bodyweight" && $0.unit != "seconds" }!
        let session: @MainActor (Double, Int) -> (before: AppData, after: AppData) = { weight, reps in
            store.start(day)
            var set = store.data.active!.sets[loaded.id]![0]; set.weight = weight; set.reps = reps; set.done = true
            store.update(loaded.id, set)
            let before = store.data
            store.finish()
            return (before, store.data)
        }
        check(WorkoutSummary.make(before: store.data, after: store.data) == nil, "no summary when nothing was saved")
        let first = session(40, 8)
        let s1 = WorkoutSummary.make(before: first.before, after: first.after)
        check(s1 != nil && s1!.completed == 1 && s1!.total > 1 && s1!.name == day.name && s1!.bests.isEmpty, "the first session is summarised, and a first attempt is not called a record")
        let second = session(45, 8)
        let s2 = WorkoutSummary.make(before: second.before, after: second.after)
        check(s2?.bests == ["\(loaded.name): 45 × 8"], "a heavier set than ever before is named as a new best: \(s2?.bests ?? [])")
        let third = session(45, 8)
        check(WorkoutSummary.make(before: third.before, after: third.after)?.bests.isEmpty == true, "matching a best is not a new best")
        let fourth = session(45, 9)
        check(WorkoutSummary.make(before: fourth.before, after: fourth.after)?.bests == ["\(loaded.name): 45 × 9"], "more repetitions at the same weight is a new best")
        check(WorkoutSummary(name: "", seconds: 30, completed: 0, total: 0, cardio: 0, energy: nil, bests: []).duration == "Under a minute" && WorkoutSummary(name: "", seconds: 2700, completed: 0, total: 0, cardio: 0, energy: nil, bests: []).duration == "45 min" && WorkoutSummary(name: "", seconds: 3900, completed: 0, total: 0, cardio: 0, energy: nil, bests: []).duration == "1 h 5 min", "durations read naturally")

        // An exercise that has never been loaded: the record is the most repetitions in one set.
        let body = Exercise(name: "Test push-up", muscle: "Chest", sets: 2, low: 6, high: 15, weight: 0, increment: 0, unit: "bodyweight", rest: 60, cues: [])
        func bodyLog(_ reps: Int, _ t: TimeInterval) -> ExerciseLog { ExerciseLog(exercise: body.name, date: Date(timeIntervalSince1970: t), sets: [LiftSet(weight: 0, reps: reps, done: true)], unit: "bodyweight", key: body.key) }
        var a = AppData(); a.logs = [bodyLog(8, 1000)]
        var b = a; b.logs.append(bodyLog(10, 2000)); b.sessions = [SessionLog(day: 3, date: Date(timeIntervalSince1970: 2000), duration: 600, completed: 1, total: 2, cardio: 0)]
        check(WorkoutSummary.make(before: a, after: b)?.bests == ["Test push-up: 10 in one set"], "more repetitions than ever before in a bodyweight exercise is a new best")
        var c = a; c.logs.append(bodyLog(8, 2000)); c.sessions = b.sessions
        check(WorkoutSummary.make(before: a, after: c)?.bests.isEmpty == true, "the same number of repetitions is not")
    }

    section("optional body weight") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = LocalFile(url: folder.appendingPathComponent("Olympus/local.json"))
        let store = Store(local: file)
        check(store.data.bodyWeights == nil && BackupValidation.valid(store.data), "nothing is recorded, or required, until a reading is added")
        check(store.logWeight(165) && store.data.bodyWeights?.count == 1 && store.data.bodyWeights?.first?.pounds == 165, "a reading is saved")
        check(store.logWeight(164.26) && store.data.bodyWeights?.count == 1 && store.data.bodyWeights?.first?.pounds == 164.3, "a second reading the same day replaces the first, to one decimal")
        let yesterday = Date().addingTimeInterval(-86_400)
        check(store.logWeight(166, on: yesterday) && store.data.bodyWeights?.map(\.pounds) == [166, 164.3], "readings are kept in date order")
        check(!store.logWeight(.nan) && !store.logWeight(.infinity) && !store.logWeight(0) && !store.logWeight(-150) && !store.logWeight(5000) && store.data.bodyWeights?.count == 2, "numbers that cannot be a body weight are refused and change nothing")
        check(!store.logWeight(160, on: Date().addingTimeInterval(5 * 86_400)) && store.data.bodyWeights?.count == 2, "a reading dated in the future is refused")
        check(Store(local: file).data.bodyWeights?.count == 2, "readings survive a relaunch")
        let id = store.data.bodyWeights!.first!.id
        store.removeWeight(id); store.removeWeight(UUID())
        check(store.data.bodyWeights?.count == 1 && store.data.bodyWeights?.first?.pounds == 164.3, "a reading can be removed; removing an unknown one changes nothing")
        store.data.unitKG = true
        check(store.logWeight(75, on: yesterday) && abs((store.data.bodyWeights?.first?.pounds ?? 0) - 165.3) < 0.05, "a reading entered in kilograms is stored in pounds")
        check(BodyWeight.text(165.3, kg: true) == "75 kg" && BodyWeight.text(165, kg: false) == "165 lb" && BodyWeight.text(164.3, kg: false) == "164.3 lb", "readings are shown in the chosen unit")
        var bad = store.data; bad.bodyWeights = [WeightEntry(date: Date(), pounds: .nan)]
        check(!BackupValidation.valid(bad), "a backup with an impossible reading is refused")
        let same = WeightEntry(date: Date(), pounds: 150); bad.bodyWeights = [same, same]
        check(!BackupValidation.valid(bad), "a backup with a repeated reading is refused")
        // An older backup, with no body-weight field at all, still loads.
        let old = try! JSONEncoder().encode(AppData())
        check((try? BackupValidation.decode(old))?.bodyWeights == nil, "records saved before this version load unchanged")
    }

    section("reminders") {
        let days = CustomPlanner.build(TrainingPreferences()).days
        let training = days.filter { $0.minutes > 0 }
        check(Reminders.workouts(days: days, settings: nil).isEmpty && Reminders.workouts(days: days, settings: ReminderSettings()).isEmpty, "nothing is scheduled until reminders are turned on")
        var on = ReminderSettings(); on.workoutReminders = true; on.hour = 7; on.minute = 15
        let requests = Reminders.workouts(days: days, settings: on)
        check(requests.count == training.count && Set(requests.map(\.weekday)) == Set(training.map(\.weekday)) && requests.allSatisfy { $0.hour == 7 && $0.minute == 15 }, "one reminder for each training day, at the chosen time, and none on rest days")
        check(Set(requests.map(\.id)).count == requests.count && requests.allSatisfy { $0.id.hasPrefix(Reminders.workoutPrefix) }, "each reminder can be replaced or removed by its own name")
        check(requests.allSatisfy { r in !["miss", "streak", "lazy", "fail", "should"].contains { (r.title + r.body).lowercased().contains($0) } }, "reminders say what is planned, without pressure")
        on.hour = 24
        check(Reminders.workouts(days: days, settings: on).isEmpty && !Reminders.valid(on), "an impossible time schedules nothing")
        var data = AppData(); data.reminders = on
        check(!BackupValidation.valid(data), "and is refused in a backup")

        let now = Date(timeIntervalSince1970: 5_000_000)
        var rest = ReminderSettings(); rest.restAlerts = true
        check(Reminders.rest(until: now + 90, next: "Push-up", settings: rest, now: now)?.date == now + 90 && Reminders.rest(until: now + 90, next: "Push-up", settings: rest, now: now)?.body == "Next: Push-up", "rest ending is announced at the right moment with the next exercise")
        check(Reminders.rest(until: now + 90, next: nil, settings: ReminderSettings(), now: now) == nil && Reminders.rest(until: nil, next: nil, settings: rest, now: now) == nil, "nothing is scheduled when rest alerts are off or no rest is running")
        check(Reminders.rest(until: now - 5, next: nil, settings: rest, now: now) == nil && Reminders.rest(until: now + 7200, next: nil, settings: rest, now: now) == nil, "a rest that is already over, or implausibly long, schedules nothing")
    }
}
