import Foundation

// 2.1 record-integrity suite: day keys, dietary filtering, meal snapshots, exercise history and session closing.

private func meal(_ name: String) -> Meal { MealPlanner.library.first { $0.name == name }! }
private func prefs(_ excluded: String = "", vegetarian: Bool = false, vegan: Bool = false) -> FoodPreferences {
    var p = FoodPreferences(); p.excluded = excluded; p.vegetarian = vegetarian; p.vegan = vegan; return p
}
private func total(_ data: AppData, _ key: String, _ weekday: Int) -> MealTotals {
    MealTotals.calculate(meals: MealLog.resolved(data, key: key, weekday: weekday), logged: data.meals[key] ?? [], portions: data.mealPortions?[key] ?? [:], extra: data.extraFoods?[key] ?? [])
}

func runIntegrityTests() throws {
    let key = "2026-12-02"; let weekday = 4 // a Wednesday

    try section("day key") {
        let utc = TimeZone(secondsFromGMT: 0)!; let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        let late = DayKey.calendar(utc).date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 23, minute: 30))!
        check(DayKey.make(late, zone: utc) == "2026-12-02", "key is ASCII yyyy-MM-dd")
        check(DayKey.make(late, zone: tokyo) == "2026-12-03", "key follows the device time zone")
        let early = DayKey.calendar(utc).date(from: DateComponents(year: 987, month: 1, day: 5))!
        check(DayKey.make(early, zone: utc) == "0987-01-05", "key is zero padded")
        check(DayKey.weekday(key) == weekday, "weekday from key")
        check(DayKey.weekday("2028-02-29") != nil && DayKey.weekday("2027-02-29") == nil, "leap days only when real")
        for bad in ["2026-02-30", "2026-13-01", "2026-00-10", "abcd-ef-gh", "2026-1-1", "2026-12-02 ", "", "٢٠٢٦-١٢-٠٢", "2569/12/02"] {
            check(!DayKey.valid(bad), "reject malformed key \(bad)")
        }
        // The key never depends on the user's calendar or numbering system.
        var buddhist = Calendar(identifier: .buddhist); buddhist.timeZone = utc
        check(buddhist.component(.year, from: late) != 2026 && DayKey.make(late, zone: utc).hasPrefix("2026-"), "Gregorian year regardless of device calendar")
    }

    try section("dietary filter") {
        let dairy = prefs("Dairy")
        for name in ["Eggs, oats & banana", "Yogurt oat bowl", "Turkey sandwich & fruit", "Greek yogurt & granola", "Cottage cheese & fruit", "Milk & trail mix"] {
            check(!dairy.permits(meal(name)), "dairy category excludes \(name)")
        }
        for name in ["Peanut butter toast", "Oats & soy bowl", "Chicken rice bowl", "Soy beverage & banana"] { check(dairy.permits(meal(name)), "dairy category keeps \(name)") }
        let gluten = prefs("gluten")
        for name in ["Peanut butter toast", "Turkey sandwich & fruit", "Chickpea wrap", "Hummus & pita", "Tofu breakfast scramble", "Oats & soy bowl"] { check(!gluten.permits(meal(name)), "gluten category excludes \(name)") }
        check(gluten.permits(meal("Chicken rice bowl")) && gluten.permits(meal("Cottage cheese & fruit")), "gluten category keeps rice and dairy meals")
        let nuts = prefs("nuts")
        for name in ["Peanut butter toast", "Cottage cheese & fruit", "Milk & trail mix", "Greek yogurt & granola", "Oats & soy bowl"] { check(!nuts.permits(meal(name)), "nut category excludes \(name)") }
        check(nuts.permits(meal("Eggs, oats & banana")), "nut category keeps nut-free meal")
        check(!prefs("fish").permits(meal("Salmon & rice")) && !prefs("seafood").permits(meal("Salmon & rice")) && prefs("shellfish").permits(meal("Salmon & rice")), "fish, seafood and shellfish are distinct")
        check(!prefs("eggs").permits(meal("Eggs, oats & banana")) && !prefs("egg").permits(meal("Turkey sandwich & fruit")), "plural matches singular and egg includes mayonnaise")
        check(FoodPreferences.forms("tomatoes").contains("tomato") && FoodPreferences.forms("berries").contains("berry") && FoodPreferences.forms("nuts").contains("nut"), "singular forms")
        for name in ["Tofu breakfast scramble", "Oats & soy bowl", "Edamame & fruit", "Tofu stir fry", "Soy beverage & banana"] { check(!prefs("soy").permits(meal(name)), "soy category excludes \(name)") }
        check(prefs("soy").permits(meal("Chickpea wrap")) && !prefs("sesame").permits(meal("Chickpea wrap")) && !prefs("sesame").permits(meal("Hummus & pita")), "sesame includes tahini and hummus")
        check(prefs(" Dairy , NUTS ").conflicts(meal("Milk & trail mix")) == ["dairy", "nuts"], "conflicts name the person's own terms")
        check(prefs("butter").permits(meal("Peanut butter toast")) && !prefs("peanut butter").permits(meal("Peanut butter toast")), "plant butters are not dairy butter")
        let vegan = prefs(vegan: true); let vegetarian = prefs(vegetarian: true)
        check(Plan.meals.filter(vegan.permits).map(\.name) == ["Peanut butter toast"], "only the plant-based starter meal passes as vegan")
        check(MealPlanner.extra.allSatisfy(vegan.permits), "plant-based library is vegan")
        check(Plan.slots.allSatisfy { MealPlanner.options($0, vegan).count >= 2 }, "two vegan options in every slot")
        check(vegetarian.permits(meal("Yogurt oat bowl")) && !vegetarian.permits(meal("Chicken rice bowl")) && !vegetarian.permits(meal("Salmon & rice")), "vegetarian excludes meat and fish only")
        check(prefs().conflicts(meal("Chicken rice bowl")).isEmpty, "no preferences, no conflicts")
    }

    try section("meal planning") {
        // Unchanged for people with no preferences: same starter rotation as 2.0 on every weekday and swap count.
        var same = true
        for day in 1...7 { for swaps in 0...5 {
            var d = AppData(); for slot in Plan.slots { d.swaps[key + slot] = swaps }
            if MealPlanner.planned(d, key: key, weekday: day) != MealLog.legacyDay(d, key: key, weekday: day) { same = false }
        } }
        check(same, "default rotation unchanged from 2.0")
        // Preferences are enforced with no generated plan (2.0 ignored them here).
        var d = AppData(); d.foodPreferences = prefs(vegan: true)
        for day in 1...7 {
            let planned = MealPlanner.planned(d, key: key, weekday: day)
            check(planned.count == Plan.slots.count && planned.allSatisfy(d.foodPreferences!.permits), "vegan day \(day) is fully planned and permitted")
        }
        check(MealLog.legacyDay(d, key: key, weekday: weekday).contains { !d.foodPreferences!.permits($0) }, "2.0 rules did show excluded meals (regression guard)")
        // A saved plan made before preferences changed no longer shows excluded meals.
        var saved = AppData(); saved.mealPlans = [key: MealPlanner.choose(prefs: prefs(), calories: 2600, protein: 120, day: weekday)!.map(\.id)]
        check(MealPlanner.planned(saved, key: key, weekday: weekday).map(\.id) == saved.mealPlans![key]!, "saved plan shown as saved")
        saved.foodPreferences = prefs(vegetarian: true)
        let after = MealPlanner.planned(saved, key: key, weekday: weekday)
        check(after.allSatisfy(saved.foodPreferences!.permits) && after.count == Plan.slots.count, "saved plan re-filtered after preferences change")
        // No permitted meal means an explicit gap, never a substitute.
        var strict = AppData(); strict.foodPreferences = prefs("gluten")
        let gapped = MealPlanner.planned(strict, key: key, weekday: weekday)
        check(MealPlanner.missingSlots(gapped) == ["Breakfast"] && gapped.allSatisfy(strict.foodPreferences!.permits), "slot with no permitted meal is reported missing")
        strict.foodPreferences = prefs("rice, oats, bread, tofu, chickpea, yogurt, cheese, edamame, hummus, beef, salmon, beans, milk, soy, banana, peanut")
        let none = MealPlanner.planned(strict, key: key, weekday: weekday)
        check(none.allSatisfy(strict.foodPreferences!.permits) && Set(MealPlanner.missingSlots(none)).union(none.map(\.slot)) == Set(Plan.slots), "every slot is either permitted or missing")
        check(MealPlanner.missingSlots(MealPlanner.planned(AppData(), key: key, weekday: weekday)).isEmpty, "nothing missing by default")
    }

    try section("meal log snapshots") {
        var d = AppData()
        let chicken = meal("Chicken rice bowl")
        check(MealLog.resolved(d, key: key, weekday: weekday).contains(chicken), "chicken is the default Wednesday lunch")
        MealLog.toggle(&d, meal: chicken, key: key)
        check(d.meals[key] == [chicken.id] && d.mealSnapshots?[key]?[chicken.id] == chicken, "logging stores a snapshot")
        let before = total(d, key, weekday)
        check(before.calories == 700 && before.protein == 43, "logged totals")
        // Changing preferences, generating a plan or swapping cannot rewrite what was eaten.
        d.foodPreferences = prefs(vegan: true)
        let day = MealLog.resolved(d, key: key, weekday: weekday)
        check(day.first { $0.slot == "Lunch" } == chicken, "logged meal stays after going vegan")
        check(day.filter { $0.slot != "Lunch" }.allSatisfy(d.foodPreferences!.permits), "unlogged slots follow new preferences")
        d.mealPlans = [key: MealPlanner.choose(prefs: d.foodPreferences!, calories: 2600, protein: 120, day: weekday)!.map(\.id)]
        d.swaps[key + "Lunch"] = 3
        let later = total(d, key, weekday)
        check(later.calories == before.calories && later.protein == before.protein, "history totals unchanged by plan and preference changes")
        check(MealLog.resolved(d, key: key, weekday: weekday).filter { $0.slot == "Lunch" } == [chicken], "one lunch shown: the logged one")
        check(!MealLog.swap(&d, meal: chicken, key: key), "a logged meal cannot be swapped")
        // Portions still apply to the snapshot.
        d.mealPortions = [key: [chicken.id: 1.5]]
        check(total(d, key, weekday).calories == 1050, "portion applies to snapshot")
        d.mealPortions = nil
        // A snapshot outlives the catalog entry it came from.
        let retired = Meal(name: "Retired catalog meal", slot: "Dinner", calories: 480, protein: 31, ingredients: ["x"], method: "y")
        MealLog.toggle(&d, meal: retired, key: key)
        check(total(d, key, weekday).calories == 700 + 480 && MealLog.resolved(d, key: key, weekday: weekday).contains(retired), "meal no longer in the catalog still counts")
        // Unlogging removes the snapshot and the slot returns to the current, permitted plan.
        MealLog.toggle(&d, meal: chicken, key: key); MealLog.toggle(&d, meal: retired, key: key)
        check(d.meals[key] == nil && d.mealSnapshots?[key] == nil, "unlogging clears the snapshot and empty day")
        check(MealLog.resolved(d, key: key, weekday: weekday).allSatisfy(d.foodPreferences!.permits), "after unlogging the slot follows preferences")
        // A 2.0 log without a snapshot is still shown even when today's plan differs.
        var old = AppData(); old.meals[key] = ["Turkey sandwich & fruit"]
        check(total(old, key, weekday).calories == 680, "legacy logged id not in today's plan still counts")
        // Logged personal recipe survives removal of its day selection.
        var personal = AppData()
        let mine = Meal(name: "Grandma's stew", slot: "Dinner", calories: 520, protein: 28, ingredients: ["stew"], method: "simmer", customID: "personal-1")
        personal.recipeSelections = [key: ["Dinner": mine]]
        MealLog.toggle(&personal, meal: mine, key: key)
        personal.recipeSelections = nil
        check(total(personal, key, weekday).calories == 520, "logged personal recipe survives selection removal")
        // Bounded per day.
        var many = AppData()
        for i in 0..<(MealLog.maxPerDay + 5) { MealLog.toggle(&many, meal: Meal(name: "m\(i)", slot: "Snack", calories: 1, protein: 0, ingredients: [], method: ""), key: key) }
        check(many.meals[key]?.count == MealLog.maxPerDay && many.mealSnapshots?[key]?.count == MealLog.maxPerDay, "per-day log is bounded")
    }

    try section("meal log migration") {
        // 2.0 data: ids only. Totals as 2.0 showed them must be frozen before stricter rules apply.
        var old = AppData()
        old.meals[key] = ["Chicken rice bowl", "Peanut butter toast"]
        old.foodPreferences = prefs(vegan: true) // saved in 2.0, which ignored it on unplanned days
        let legacy = MealTotals.calculate(meals: MealLog.legacyDay(old, key: key, weekday: weekday), logged: old.meals[key]!, portions: [:], extra: [])
        let migrated = MealLog.migrate(old)
        check(migrated.mealSnapshots?[key]?.count == 2, "migration snapshots each logged meal")
        let now = total(migrated, key, weekday)
        check(now.calories == legacy.calories && now.protein == legacy.protein && now.calories == 950, "totals identical before and after migration")
        let again = MealLog.migrate(migrated)
        check(again.mealSnapshots == migrated.mealSnapshots && again.meals == migrated.meals, "migration is idempotent")
        // Swapped and generated 2.0 days resolve exactly as 2.0 did.
        var swapped = AppData(); swapped.swaps[key + "Lunch"] = 1; swapped.meals[key] = ["Turkey sandwich & fruit"]
        check(MealLog.migrate(swapped).mealSnapshots?[key]?["Turkey sandwich & fruit"] == meal("Turkey sandwich & fruit"), "swapped day migrates")
        var custom = AppData()
        let mine = Meal(name: "Chili", slot: "Dinner", calories: 610, protein: 40, ingredients: ["beans"], method: "cook", customID: "personal-9")
        custom.recipeSelections = [key: ["Dinner": mine]]; custom.meals[key] = ["personal-9"]
        check(MealLog.migrate(custom).mealSnapshots?[key]?["personal-9"] == mine, "personal recipe log migrates from its selection")
        // Nothing is deleted when an id or key cannot be resolved.
        var odd = AppData(); odd.meals["not-a-day"] = ["Chicken rice bowl", "ghost"]; odd.meals[key] = ["ghost"]
        let kept = MealLog.migrate(odd)
        check(kept.meals == odd.meals && kept.mealSnapshots == nil && BackupValidation.valid(kept), "unresolvable logs are kept untouched and stay loadable")
        var crowded = AppData(); crowded.meals[key] = Set((0..<(MealLog.maxPerDay + 1)).map { "m\($0)" }).union(["Chicken rice bowl"])
        check(MealLog.migrate(crowded).mealSnapshots == nil && BackupValidation.valid(MealLog.migrate(crowded)), "oversized legacy day is left as ids")
        check(MealLog.migrate(AppData()).mealSnapshots == nil, "nothing to migrate leaves data unchanged")
        // Files written by 2.0 (without the new fields) still load.
        let v20 = #"{"logs":[{"id":"8B1A9953-4C4E-4B2A-9C5E-1F2D3A4B5C6D","exercise":"Leg press","date":0,"sets":[{"id":"8B1A9953-4C4E-4B2A-9C5E-1F2D3A4B5C6E","weight":40,"reps":10,"done":true,"reserve":2}]}],"sessions":[],"meals":{"2026-12-02":["Chicken rice bowl"]},"grocery":[],"profile":{"calories":2600,"protein":120,"audio":true,"health":false,"beginner":true,"checkIn":{"sleep":8,"energy":3,"soreness":2}},"swaps":{}}"#
        let loaded = try BackupValidation.decode(Data(v20.utf8))
        check(loaded.logs.first?.unit == nil && loaded.mealSnapshots == nil && loaded.active == nil, "2.0 file decodes with new fields absent")
        check(total(MealLog.migrate(loaded), key, weekday).calories == 700, "2.0 file migrates on load")
    }

    try section("meal swap") {
        var d = AppData()
        let first = MealLog.resolved(d, key: key, weekday: weekday).first { $0.slot == "Lunch" }!
        check(MealLog.swap(&d, meal: first, key: key), "swap an unplanned day")
        let second = MealLog.resolved(d, key: key, weekday: weekday).first { $0.slot == "Lunch" }!
        check(second != first && second.slot == "Lunch", "swap shows a different lunch")
        d.swaps[key + "Lunch"] = 99_999
        check(MealLog.swap(&d, meal: second, key: key) && (0...100_000).contains(d.swaps[key + "Lunch"]!) && BackupValidation.valid(d), "swap counter stays within the saved range")
        // Generated plan: swap stays inside permitted options and keeps the plan valid.
        var v = AppData(); v.foodPreferences = prefs(vegan: true)
        v.mealPlans = [key: MealPlanner.choose(prefs: v.foodPreferences!, calories: 2600, protein: 120, day: weekday)!.map(\.id)]
        let lunch = MealLog.resolved(v, key: key, weekday: weekday).first { $0.slot == "Lunch" }!
        check(MealLog.swap(&v, meal: lunch, key: key), "swap a generated plan")
        let swapped = MealLog.resolved(v, key: key, weekday: weekday).first { $0.slot == "Lunch" }!
        check(swapped != lunch && v.foodPreferences!.permits(swapped) && MealPlanner.validated(v.mealPlans![key]!, prefs: v.foodPreferences!) != nil, "swapped plan is permitted and valid")
        // A stand-in for a since-excluded saved meal can be swapped (2.0 silently did nothing).
        var s = AppData(); s.mealPlans = [key: MealPlanner.choose(prefs: prefs(), calories: 2600, protein: 120, day: weekday)!.map(\.id)]
        s.foodPreferences = prefs(vegan: true)
        let standIn = MealLog.resolved(s, key: key, weekday: weekday).first { $0.slot == "Dinner" }!
        check(MealLog.swap(&s, meal: standIn, key: key), "stand-in meal can be swapped")
        let chosen = MealLog.resolved(s, key: key, weekday: weekday).first { $0.slot == "Dinner" }!
        check(s.foodPreferences!.permits(chosen) && s.mealPlans![key]!.contains(chosen.id) && Set(s.mealPlans![key]!).count == Plan.slots.count, "swap replaces the excluded saved choice")
        // Personal selection: swap removes it; a missing selection is a no-op.
        var p = AppData(); let mine = Meal(name: "Stew", slot: "Dinner", calories: 500, protein: 30, ingredients: [], method: "", customID: "personal-2")
        check(!MealLog.swap(&p, meal: mine, key: key), "nothing to remove")
        p.recipeSelections = [key: ["Dinner": mine]]
        check(MealLog.swap(&p, meal: mine, key: key) && p.recipeSelections?[key]?["Dinner"] == nil, "swap removes a personal selection")
    }

    try section("snapshot validation") {
        var d = AppData(); MealLog.toggle(&d, meal: meal("Salmon & rice"), key: key)
        let round = try BackupValidation.decode(JSONEncoder().encode(d))
        check(round.mealSnapshots == d.mealSnapshots, "snapshots survive backup round trip")
        var badKey = d; badKey.mealSnapshots = ["tomorrow": d.mealSnapshots![key]!]
        var badID = d; badID.mealSnapshots = [key: ["other": meal("Salmon & rice")]]
        var badValue = d; badValue.mealSnapshots = [key: ["Huge": Meal(name: "Huge", slot: "Dinner", calories: 20_000, protein: 10, ingredients: [], method: "")]]
        var badNutrient = d; badNutrient.mealSnapshots = [key: ["N": Meal(name: "N", slot: "Dinner", calories: 10, protein: 1, ingredients: [], method: "", nutrition: RecipeNutrients(values: ["Sodium": -1]))]]
        for (bad, why) in [(badKey, "day key"), (badID, "id mismatch"), (badValue, "calories"), (badNutrient, "nutrient")] { check(!BackupValidation.valid(bad), "reject snapshot with bad \(why)") }
        check(BackupValidation.valid(AppData()), "empty records are valid")
    }

    try section("exercise history") {
        let perHand = Exercise(name: "Goblet squat", muscle: "Quadriceps", sets: 3, low: 10, high: 15, weight: 25, increment: 5, unit: "lbs / hand", rest: 120, cues: [])
        let total = Exercise(name: "Goblet squat", muscle: "Quadriceps", sets: 3, low: 10, high: 15, weight: 25, increment: 5, unit: "total lbs", rest: 120, cues: [])
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        func done(_ w: Double, _ reps: Int = 15) -> [LiftSet] { (0..<3).map { _ in LiftSet(weight: w, reps: reps, done: true, reserve: 2) } }
        let logs = [
            ExerciseLog(exercise: "Goblet squat", date: t0, sets: done(30)),
            ExerciseLog(exercise: "Goblet squat", date: t0 + 86400, sets: done(50), unit: "total lbs"),
            ExerciseLog(exercise: "Goblet squat", date: t0 + 2 * 86400, sets: done(20), excludeFromProgression: true, unit: "lbs / hand")
        ]
        check(ExerciseHistory.previous(logs, for: total)?.first?.weight == 50, "same convention is used")
        check(ExerciseHistory.previous(logs, for: perHand)?.first?.weight == 30, "other convention and easy sessions are skipped; 2.0 log without unit still counts")
        check(Progression.next(exercise: perHand, previous: ExerciseHistory.previous(logs, for: perHand)) == 35, "progression never jumps to another convention's load")
        check(ExerciseHistory.comparableLogs(logs, for: total).count == 2 && ExerciseHistory.previous([], for: total) == nil, "comparable history")
        // Finishing a workout records the convention.
        var d = AppData()
        let dayPlan = DayPlan(weekday: 6, name: "Legs", location: "Home", symbol: "figure.strengthtraining.traditional", minutes: 40, exercises: [total], cardio: 0, note: "")
        d.active = ActiveSession(day: 6, date: t0, sets: [total.id: done(50)], snapshot: dayPlan)
        let finished = SessionCommit.finish(d, at: t0 + 1800, energy: nil)!
        check(finished.logs.first?.unit == "total lbs" && finished.logs.first?.date == t0 + 1800 && finished.sessions.first?.duration == 1800, "finished log carries unit, date and duration")
        // Plateau review compares one convention only.
        let stuck = (0..<3).map { ExerciseLog(exercise: "Goblet squat", date: t0 + Double($0) * 86400, sets: done(40, 12), unit: "total lbs") }
        check(TrainingInsight.plateau(stuck, exercise: "Goblet squat", unit: "total lbs") && !TrainingInsight.plateau(stuck, exercise: "Goblet squat", unit: "lbs / hand") && TrainingInsight.plateau(stuck, exercise: "Goblet squat"), "plateau heuristic is per convention")
        var long = AppData(); long.logs = [ExerciseLog(exercise: "x", date: t0, sets: done(1), unit: String(repeating: "u", count: 61))]
        check(!BackupValidation.valid(long), "reject oversized unit text")
    }

    try section("exercise identity") {
        func lift(_ name: String, uid: String? = nil, unit: String = "lbs / hand") -> Exercise { Exercise(name: name, muscle: "Back", sets: 3, low: 8, high: 12, weight: 20, increment: 5, unit: unit, rest: 90, cues: [], uid: uid) }
        func done(_ w: Double) -> [LiftSet] { (0..<3).map { _ in LiftSet(weight: w, reps: 12, done: true, reserve: 2) } }
        let t0 = Date(timeIntervalSince1970: 6_000_000)
        check(Exercise.nameKey("  Push-Up ") == "push-up" && Exercise.nameKey("Goblet   squat") == Exercise.nameKey("goblet squat"), "name key ignores case and spacing")
        check(lift("Row").key == "row" && lift("Row", uid: "custom-1").key == "custom-1", "key follows uid when present")
        // Capitalisation no longer splits history.
        let typed = [ExerciseLog(exercise: "dumbbell row", date: t0, sets: done(30), unit: "lbs / hand")]
        check(ExerciseHistory.previous(typed, for: lift("Dumbbell Row"))?.first?.weight == 30, "history matches regardless of capitalisation")
        // A person's own exercise keeps its history through a rename; nothing else inherits it.
        let mine = lift("My row", uid: "custom-1")
        var d = AppData()
        d.active = ActiveSession(day: 2, date: t0, sets: [mine.id: done(40)], snapshot: DayPlan(weekday: 2, name: "Pull", location: "Home", symbol: "dumbbell", minutes: 40, exercises: [mine], cardio: 0, note: ""))
        let saved = SessionCommit.finish(d, at: t0 + 1200, energy: nil)!
        check(saved.logs[0].key == "custom-1" && saved.logs[0].exercise == "My row", "log stores the stable key and the name as logged")
        let renamed = lift("Barbell row", uid: "custom-1")
        check(ExerciseHistory.previous(saved.logs, for: renamed)?.first?.weight == 40, "renamed exercise keeps its history")
        check(ExerciseHistory.previous(saved.logs, for: lift("My row")) == nil, "a different exercise with the old name inherits nothing")
        check(TrainingInsight.plateau(saved.logs, key: "custom-1") == false && ProgressSeries.make(saved.logs, key: "custom-1").points.count == 1, "insights and charts follow the key")
        // Identity chosen by the routine editor.
        check(ManualRoutine.identity(original: mine, newName: "Anything") == "custom-1", "own exercise keeps uid on rename")
        check(ManualRoutine.identity(original: Plan.leg, newName: " leg  PRESS ") == nil, "library exercise edited under the same name stays a library exercise")
        let forked = ManualRoutine.identity(original: Plan.leg, newName: "Sled push")
        check(forked?.hasPrefix("custom-") == true && forked != ManualRoutine.identity(original: Plan.leg, newName: "Sled push"), "renamed library exercise becomes a new exercise with a fresh uid")
        check(ManualRoutine.identity(original: lift("Old custom name"), newName: "New name") == "old custom name", "legacy custom exercise keeps the history filed under its old name")
        check(ManualRoutine.identity(original: lift(""), newName: "Brand new")?.hasPrefix("custom-") == true, "new exercise gets a uid")
        // Adjusted copies of a workout keep the identity.
        let plan = DayPlan(weekday: 2, name: "Pull", location: "Home", symbol: "dumbbell", minutes: 40, exercises: [mine, lift("Curl", uid: "custom-2")], cardio: 0, note: "")
        check(QuickPlan.easier(plan).exercises.map(\.uid) == ["custom-1", "custom-2"], "easier session keeps identities")
        check(QuickPlan.shorten(plan, minutes: 12).exercises.allSatisfy { $0.uid != nil }, "shortened session keeps identities")
        let swapIn = Exercise(name: "Band row", muscle: "Back", sets: 1, low: 10, high: 15, weight: 0, increment: 0, unit: "bodyweight", rest: 60, cues: [], uid: "custom-9")
        check(QuickPlan.replace(plan, old: mine, new: swapIn)?.exercises.first?.uid == "custom-9", "replacement brings its own identity")
        // Titles: one per key, newest name wins.
        let history = saved.logs + [ExerciseLog(exercise: "Barbell row", date: t0 + 86_400, sets: done(45), unit: "lbs / hand", key: "custom-1"), ExerciseLog(exercise: "Leg press", date: t0, sets: done(90))]
        check(ExerciseHistory.titles(history) == [ExerciseHistory.Title(key: "custom-1", name: "Barbell row"), ExerciseHistory.Title(key: "leg press", name: "Leg press")], "one title per exercise, latest name")
        check(ProgressSeries.make(history, key: "custom-1").points.map(\.value) == [40, 45], "chart joins logs across the rename")
        // Saved-file rules.
        let round = try BackupValidation.decode(JSONEncoder().encode(saved))
        check(round.logs[0].key == "custom-1", "key survives backup round trip")
        var longKey = saved; longKey.logs = [ExerciseLog(exercise: "x", date: t0, sets: done(1), key: String(repeating: "k", count: 401))]
        check(!BackupValidation.valid(longKey) && !ManualRoutine.valid(lift("x", uid: String(repeating: "u", count: 121))) && !ManualRoutine.valid(lift("x", uid: "")), "oversized or empty identities are rejected")
        var drafts = ManualRoutine.blank(); drafts[0].exercises = [lift("A", uid: "same"), lift("B", uid: "same")]
        check(ManualRoutine.build(drafts) == nil, "two exercises in a day cannot share an identity")
        drafts[0].exercises = [lift("A", uid: "one"), lift("B", uid: "two")]
        var custom = AppData(); custom.customPlan = ManualRoutine.build(drafts)
        check(custom.customPlan != nil && (try? BackupValidation.decode(JSONEncoder().encode(custom)))?.customPlan?.days.flatMap(\.exercises).compactMap(\.uid).sorted() == ["one", "two"], "identities are saved with the routine")
    }

    section("progress series") {
        let t0 = Date(timeIntervalSince1970: 5_000_000)
        func sets(_ w: Double, _ reps: [Int], done: Bool = true) -> [LiftSet] { reps.map { LiftSet(weight: w, reps: $0, done: done) } }
        let pushups = [ExerciseLog(exercise: "Push-up", date: t0, sets: sets(0, [6, 8])), ExerciseLog(exercise: "Push-up", date: t0 + 86400, sets: sets(0, [10, 9])), ExerciseLog(exercise: "Push-up", date: t0 + 2 * 86400, sets: sets(0, [30], done: false))]
        let body = ProgressSeries.make(pushups, exercise: "Push-up")
        check(body.usesReps && body.points.map(\.value) == [8, 10], "unloaded exercise charts best reps, completed sets only")
        let loaded = pushups + [ExerciseLog(exercise: "Push-up", date: t0 + 3 * 86400, sets: sets(10, [5]))]
        let weighted = ProgressSeries.make(loaded, exercise: "Push-up")
        check(!weighted.usesReps && weighted.points.map(\.value) == [0, 0, 10], "once loaded, the chart shows load")
        check(ProgressSeries.make(pushups, exercise: "Leg press").points.isEmpty, "no logs, no points")
    }

    try section("abandoned session") {
        let start = Date(timeIntervalSince1970: 2_000_000)
        let e = Plan.leg
        let dayPlan = DayPlan(weekday: 3, name: "Lower", location: "Home", symbol: "dumbbell", minutes: 50, exercises: [e], cardio: 0, note: "")
        var a = ActiveSession(day: 3, date: start, sets: [e.id: [LiftSet(weight: 40, reps: 10, done: true)]], snapshot: dayPlan)
        a.lastActivity = start + 40 * 60
        check(SessionCommit.closing(a, at: start + 50 * 60) == start + 50 * 60, "normal finish ends when closed")
        check(SessionCommit.closing(a, at: start + 2 * 3600) == start + 2 * 3600, "a long cool-down is not treated as abandoned")
        let nextMorning = start + 14 * 3600
        check(SessionCommit.closing(a, at: nextMorning) == start + 40 * 60, "session left open overnight ends at last activity")
        var d = AppData(); d.active = a
        let closed = SessionCommit.finish(d, at: nextMorning, energy: nil)!
        check(closed.sessions.first?.duration == 40 * 60 && closed.logs.first?.date == start + 40 * 60 && closed.active == nil, "overnight session logs real duration and day")
        a.lastActivity = nil
        check(SessionCommit.closing(a, at: nextMorning) == nextMorning, "no activity timestamp keeps 2.0 behaviour")
        a.lastActivity = start - 60
        check(SessionCommit.closing(a, at: nextMorning) == nextMorning, "activity before start is ignored")
        a.lastActivity = nextMorning + 60
        check(SessionCommit.closing(a, at: nextMorning) == nextMorning, "activity after closing is ignored")
        check(SessionCommit.finish(closed, at: nextMorning, energy: nil) == nil, "finishing twice is a no-op")
    }

    section("personal bests") {
        func log(_ day: Double, _ sets: [(Double, Int, Bool)], unit: String? = "lbs / hand", name: String = "Dumbbell bench press") -> ExerciseLog {
            var l = ExerciseLog(exercise: name, date: Date(timeIntervalSince1970: day * 86_400), sets: sets.map { var s = LiftSet(weight: $0.0, reps: $0.1); s.done = $0.2; return s }); l.unit = unit; return l
        }
        let key = Exercise.nameKey("Dumbbell bench press")
        let logs = [log(1, [(40, 8, true), (40, 7, true)]), log(2, [(45, 6, true), (45, 5, true), (60, 3, false)]), log(3, [(45, 6, true), (30, 15, true)]), log(4, [(300, 5, true)], name: "Leg press")]
        let bests = PersonalBests.make(logs, key: key)
        check(bests.map(\.range) == ["1–5 reps", "6–10 reps", "11–15 reps"], "one best per rep range that has a completed set")
        check(bests[0].weight == 45 && bests[0].reps == 5 && bests[1].weight == 45 && bests[1].reps == 6 && bests[2].weight == 30, "the heaviest completed set wins; an unfinished set never counts")
        check(bests[1].date == Date(timeIntervalSince1970: 2 * 86_400), "an equal later set does not replace the first time it was done")
        check(PersonalBests.make(logs + [log(5, [(90, 8, true)], unit: "total lbs")], key: key).map(\.weight) == [90], "after a change of load convention only matching sets are compared")
        check(PersonalBests.make(logs + [log(5, [(50, 8, true)], unit: nil)], key: key).contains { $0.weight == 50 }, "sets saved before units were recorded still count")
        check(PersonalBests.make([log(1, [(0, 12, true)], name: "Push-up")], key: Exercise.nameKey("Push-up")).isEmpty && PersonalBests.make([], key: key).isEmpty, "bodyweight exercises and empty history have no bests by weight")
    }

    section("watch commands") {
        let day = Plan.days.first { !$0.exercises.isEmpty }!
        let first = day.exercises[0], began = Date(timeIntervalSince1970: 5_000_000)
        var data = AppData()
        func confirm(_ d: AppData, _ set: LiftSet?, session: Double? = 5_000_000, weight: Double? = nil, reps: Int? = nil) -> WatchCommand.Outcome {
            WatchCommand.confirm(d, day: day, setID: set?.id.uuidString, session: session, weight: weight ?? set?.weight, reps: reps ?? set?.reps)
        }
        let loose = LiftSet(weight: 40, reps: 10)
        check(confirm(data, loose) == .rejected, "no workout in progress: rejected")
        data.active = ActiveSession(day: day.weekday, date: began, sets: Dictionary(uniqueKeysWithValues: day.exercises.map { ($0.id, (0..<2).map { _ in LiftSet(weight: 40, reps: 10) }) }))
        let one = data.active!.sets[first.id]![0], two = data.active!.sets[first.id]![1]
        guard case .save(let exercise, let saved, let rest) = confirm(data, one) else { check(false, "the shown set is confirmed"); return }
        check(exercise == first.id && saved.id == one.id && saved.done && saved.reserve == 0 && rest == first.rest, "the shown set is confirmed with rest and no effort claim")
        check(confirm(data, two) == .rejected, "a set that is not next is rejected")
        check(confirm(data, one, session: 4_000_000) == .rejected && confirm(data, one, session: nil) == .rejected, "a command from another workout is rejected")
        check(confirm(data, one, weight: 45) == .rejected && confirm(data, one, reps: 11) == .rejected, "numbers that no longer match are rejected")
        check(confirm(data, one, reps: 0) == .rejected && confirm(data, nil, weight: 40, reps: 10) == .rejected && confirm(data, loose) == .rejected, "empty, missing and unknown sets are rejected")
        check(WatchCommand.confirm(data, day: nil, setID: one.id.uuidString, session: 5_000_000, weight: 40, reps: 10) == .rejected, "no plan for the workout: rejected")

        data.active!.sets[first.id]![0] = saved
        check(confirm(data, one) == .alreadySaved, "the same confirmation again is accepted and changes nothing")
        guard case .save(_, let next, _) = confirm(data, two) else { check(false, "the following set is next"); return }
        check(next.id == two.id, "after a repeat, the following set is still the next one")
        // The person corrected the set on the phone; a late duplicate with the old numbers must not undo that.
        data.active!.sets[first.id]![0].reps = 8
        check(confirm(data, one) == .rejected, "a late duplicate does not overwrite a correction")
        check(confirm(data, data.active!.sets[first.id]![0]) == .alreadySaved, "the corrected set reads as saved")
    }
}
