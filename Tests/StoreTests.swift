import Foundation

// 2.1 storage suite: the on-device file and the real Store, exercised against a temporary folder.

private func temporaryFolder() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("olympus-tests-" + UUID().uuidString)
    try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}
private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }
private func sample() -> AppData {
    var d = AppData(); d.profile.protein = 150
    d.sessions = [SessionLog(day: 2, date: Date(timeIntervalSince1970: 1_000), duration: 1800, completed: 6, total: 6, cardio: 10, name: "Upper body A")]
    return d
}

func runPersistenceTests() throws {
    try section("local file") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = LocalFile(url: folder.appendingPathComponent("Olympus/local.json"))
        if case .empty = file.load() {} else { check(false, "fresh install is empty") }
        check(!exists(file.url), "loading never creates a file")
        try file.write(sample())
        guard case .ok(let loaded) = file.load() else { check(false, "written file loads"); return }
        check(loaded.profile.protein == 150 && loaded.sessions.count == 1, "round trip keeps records")
        check(exists(file.previous), "a good launch keeps a safety copy")

        // Refuse to write anything that would not load again; the existing file is untouched.
        var invalid = sample(); invalid.profile.calories = 100
        check((try? file.write(invalid)) == nil, "invalid records are not written")
        var nonFinite = sample(); nonFinite.startingLoads = ["Leg press": .infinity]
        check((try? file.write(nonFinite)) == nil, "non-finite numbers are not written")
        if case .ok(let still) = file.load() { check(still.profile.calories == 2600, "failed write leaves the file intact") } else { check(false, "file still loads") }

        // A damaged main file is copied aside and the previous launch's copy is used.
        var newer = sample(); newer.profile.protein = 160; try file.write(newer)
        let garbage = Data("{ this is not olympus data".utf8)
        try garbage.write(to: file.url)
        guard case .restoredPrevious(let recovered, let name?) = file.load() else { check(false, "damaged file falls back to previous copy"); return }
        check(recovered.profile.protein == 150, "previous copy is from the last good launch")
        check((try? Data(contentsOf: folder.appendingPathComponent("Olympus/" + name))) == garbage, "damaged bytes are preserved exactly")
        check(file.preserved().map(\.lastPathComponent) == [name], "preserved file is listed for export")
        check((try? Data(contentsOf: file.url)) == garbage, "loading does not overwrite the damaged file")

        // Valid JSON that fails validation counts as damaged too.
        try JSONEncoder().encode(invalid).write(to: file.url)
        if case .restoredPrevious = file.load() {} else { check(false, "out-of-range file falls back") }
        check(file.preserved().count == 2, "each damaged file is kept separately")

        // No usable earlier copy: report unreadable, still preserve.
        try FileManager.default.removeItem(at: file.previous)
        try garbage.write(to: file.url)
        if case .unreadable(let kept) = file.load() { check(file.preserved().contains { $0.lastPathComponent == kept }, "unreadable file is preserved") } else { check(false, "unreadable without previous copy") }

        // Missing main file but a previous copy exists.
        try FileManager.default.removeItem(at: file.url); try file.write(sample())
        _ = file.load(); try FileManager.default.removeItem(at: file.url)
        if case .restoredPrevious(let data, nil) = file.load() { check(data.profile.protein == 150, "missing main file restores previous copy") } else { check(false, "missing main with previous copy") }

        // A file that exists but cannot be read is "unavailable": never treated as a fresh start.
        let locked = LocalFile(url: folder.appendingPathComponent("Locked/local.json"))
        try FileManager.default.createDirectory(at: locked.url, withIntermediateDirectories: true) // a directory cannot be read as a file
        if case .unavailable = locked.load() {} else { check(false, "present but unreadable file is unavailable") }
        check(locked.preserved().isEmpty, "unavailable file is not treated as damaged")

        // Preserved files can be discarded one at a time; nothing else can be deleted through this call.
        check((try? file.discardPreserved(file.url)) == nil && (try? file.discardPreserved(folder.appendingPathComponent("local-unreadable-x.json"))) == nil, "only preserved files in the Olympus folder can be discarded")
        let first = file.preserved()[0]; try file.discardPreserved(first)
        check(!exists(first) && file.preserved().count == 2, "discard removes exactly one preserved file")
        file.eraseSafetyCopies()
        check(file.preserved().isEmpty && !exists(file.previous), "safety copies can be erased")
    }
}

@MainActor func runStoreTests() throws {
    section("discarding an accidental start") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let store = Store(local: LocalFile(url: folder.appendingPathComponent("Olympus/local.json")))
        let day = Plan.days.first { $0.weekday == 3 }!
        check(!store.discardActive(), "nothing to discard when no workout is running")
        store.start(day)
        check(store.data.active.map(SessionCommit.untouched) == true, "a workout that was only started has nothing recorded")
        check(store.discardActive() && store.data.active == nil && store.data.sessions.isEmpty && store.data.logs.isEmpty, "an untouched workout can be dropped, leaving no session and no log")
        check(Store(local: store.local).data.active == nil, "and it stays dropped after a relaunch")

        store.start(day)
        let exercise = day.exercises[0]
        var set = store.data.active!.sets[exercise.id]![0]; set.done = true
        store.update(exercise.id, set)
        check(!store.discardActive() && store.data.active != nil, "a workout with a completed set cannot be discarded, only saved")
        set.done = false; store.update(exercise.id, set)
        store.data.active?.cardio = 12
        check(!store.discardActive() && store.data.active != nil, "nor can one with cardio minutes logged")
        store.finish()
        check(store.data.active == nil && store.data.sessions.count == 1, "it is saved as usual")
    }

    try section("store lifecycle") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = LocalFile(url: folder.appendingPathComponent("Olympus/local.json"))
        let store = Store(local: file)
        check(store.storage == .ready && !store.unsaved && store.error == nil && !exists(file.url), "fresh store is ready and writes nothing")
        let day = Plan.days.first { $0.weekday == 3 }! // Lower body A
        store.start(day)
        check(store.data.active != nil && exists(file.url), "starting a workout is saved immediately")
        let exercise = day.exercises[0]
        var first = store.data.active!.sets[exercise.id]![0]; first.done = true; first.weight = 40; first.reps = 10
        store.update(exercise.id, first)
        check(store.data.active?.lastActivity != nil, "set changes stamp last activity")

        // Force quit and relaunch mid-workout: nothing completed is lost.
        let relaunched = Store(local: file)
        check(relaunched.data.active?.sets[exercise.id]?.first == first, "completed set survives relaunch")
        check(relaunched.activeDay?.name == day.name, "active workout resumes with its plan")

        // Typos are clamped, not saved as unloadable values.
        var typo = first; typo.weight = 1_350_000; typo.reps = 9_999; typo.reserve = 42
        relaunched.update(exercise.id, typo)
        let saved = relaunched.data.active!.sets[exercise.id]![0]
        check(saved.weight == Limits.maxLoad && saved.reps == Limits.maxReps && saved.reserve == 5, "set entry is clamped to the saved range")
        var nan = first; nan.weight = .nan
        relaunched.update(exercise.id, nan)
        check(relaunched.data.active!.sets[exercise.id]![0] == saved, "non-finite entry is ignored")
        relaunched.applyLoad(exercise, 9_000_000)
        check(relaunched.data.startingLoads?[exercise.key] == Limits.maxLoad && relaunched.error == nil, "custom load is clamped")
        relaunched.update(exercise.id, first)

        relaunched.finish(energy: 250)
        check(relaunched.data.active == nil && relaunched.data.sessions.count == 1 && relaunched.data.logs.count == 1, "finish commits session and log together")
        check(relaunched.data.logs[0].unit == exercise.unit && relaunched.data.sessions[0].activeCalories == 250, "log records the load convention")
        relaunched.finish(energy: 250)
        check(relaunched.data.sessions.count == 1 && relaunched.data.logs.count == 1, "finishing twice adds nothing")
        let third = Store(local: file)
        check(third.data.sessions.count == 1 && third.data.logs.count == 1 && third.data.active == nil && third.error == nil, "finished workout is on disk")
        check(third.previous(exercise)?.first?.weight == 40, "next session prefills from the saved log")
        // Starting loads are filed by the stable key; loads saved under the name by earlier versions still apply.
        var legacy = AppData(); legacy.startingLoads = ["Dead bug": 5, "Leg press": 60]
        let fourth = Store(local: LocalFile(url: folder.appendingPathComponent("Loads/local.json")))
        check(fourth.restore(legacy) && fourth.recommendation(Plan.leg) == 60, "starting load saved under the name is still used")
        fourth.setStarting(Plan.leg, 70)
        check(fourth.data.startingLoads?["leg press"] == 70 && fourth.data.startingLoads?["Leg press"] == nil && fourth.recommendation(Plan.leg) == 70, "new starting load is filed under the key")
    }

    try section("store safety") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = LocalFile(url: folder.appendingPathComponent("Olympus/local.json"))
        let store = Store(local: file)
        store.data.profile.protein = 150

        // A change the file format cannot hold is refused; everything else is untouched.
        store.data.profile.calories = 100
        check(store.data.profile.calories == 2600 && store.data.profile.protein == 150 && store.error != nil, "out-of-range change is refused")
        store.error = nil
        var bad = FitnessProfile(); bad.age = 2
        store.data.fitnessProfile = bad
        check(store.data.fitnessProfile == nil && store.error != nil, "invalid profile is refused")
        store.error = nil
        if case .ok(let disk) = file.load() { check(disk.profile.calories == 2600 && disk.profile.protein == 150, "disk always holds loadable records") } else { check(false, "file loads after refused changes") }

        // Meals: logging through the store snapshots the meal for that day.
        let now = Date(); let lunch = store.meals(now).first { $0.slot == "Lunch" }!
        store.toggleMeal(lunch, now)
        let eaten = store.totals(now)
        check(eaten.calories == lunch.calories && store.data.mealSnapshots?[store.key(now)]?[lunch.id] == lunch, "store logs a snapshot")
        var vegan = FoodPreferences(); vegan.vegan = true; store.data.foodPreferences = vegan
        check(store.totals(now).calories == eaten.calories && store.meals(now).contains(lunch), "store history survives a preference change")
        store.swap(lunch, now)
        check(store.meals(now).contains(lunch), "logged meal is not swapped")
        check(Store(local: file).totals(now).calories == eaten.calories, "logged meal totals survive relaunch")

        // Restore: validated, migrated, and refused during a workout.
        var backup = AppData(); backup.meals["2026-12-02"] = ["Chicken rice bowl"]; backup.profile.protein = 175
        check(store.restore(backup) && store.data.profile.protein == 175 && store.data.mealSnapshots?["2026-12-02"]?["Chicken rice bowl"] != nil, "restore replaces records and upgrades old logs")
        var broken = backup; broken.profile.protein = 5
        check(!store.restore(broken) && store.data.profile.protein == 175, "invalid backup changes nothing")
        store.start(Plan.days.first { $0.weekday == 3 }!)
        check(!store.restore(AppData()) && store.data.profile.protein == 175, "no restore during a workout")
        check(!store.eraseEverything() && store.data.active != nil, "no erase during a workout")
        store.finish()

        // Delete everything, including safety copies.
        _ = Store(local: file) // a launch creates the previous-launch copy
        check(exists(file.previous), "safety copy exists before erase")
        check(store.eraseEverything(), "erase succeeds when idle")
        check(store.data.sessions.isEmpty && store.data.mealSnapshots == nil && !exists(file.previous) && file.preserved().isEmpty, "erase removes records and safety copies")
        if case .ok(let empty) = file.load() { check(empty.sessions.isEmpty && empty.profile.protein == 120, "erased state is what is on disk") } else { check(false, "erased file loads") }
    }

    try section("store recovery") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let file = LocalFile(url: folder.appendingPathComponent("Olympus/local.json"))
        var first: Store? = Store(local: file)
        first!.data.profile.protein = 150
        first = nil
        _ = Store(local: file) // second launch: safety copy now holds protein 150
        try Data("corrupt".utf8).write(to: file.url)
        let recovered = Store(local: file)
        check(recovered.storage == .ready && recovered.data.profile.protein == 150 && recovered.error != nil, "damaged file: previous copy loaded and the owner is told")
        check(file.preserved().count == 1, "damaged file kept for export")
        recovered.data.profile.protein = 155
        check(file.preserved().count == 1 && !recovered.unsaved, "saving after recovery leaves the preserved file alone")

        // File present but unreadable (as when the phone is still locked): no changes, no overwrite, then a clean reopen.
        let lockedFolder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: lockedFolder) }
        let locked = LocalFile(url: lockedFolder.appendingPathComponent("Olympus/local.json"))
        try FileManager.default.createDirectory(at: locked.url, withIntermediateDirectories: true)
        let waiting = Store(local: locked)
        check(waiting.storage == .waitingForUnlock && waiting.error == nil, "unreadable file puts the store on hold without alarm")
        waiting.data.profile.protein = 199
        waiting.start(Plan.days.first { $0.weekday == 3 }!)
        check(waiting.data.profile.protein == 120 && waiting.data.active == nil && waiting.error != nil, "changes are refused while on hold")
        var isDirectory: ObjCBool = false
        check(FileManager.default.fileExists(atPath: locked.url.path, isDirectory: &isDirectory) && isDirectory.boolValue, "the unreadable file is never replaced")
        try FileManager.default.removeItem(at: locked.url); var real = AppData(); real.profile.protein = 180; try locked.write(real)
        waiting.reopenIfNeeded()
        check(waiting.storage == .ready && waiting.data.profile.protein == 180, "records load once the file is readable")
        waiting.data.profile.protein = 185
        check(Store(local: locked).data.profile.protein == 185, "saving works after reopening")

        // A failed write keeps changes in memory, says so once, and succeeds on retry.
        let fullFolder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: fullFolder) }
        let blocker = fullFolder.appendingPathComponent("Olympus")
        try Data("not a folder".utf8).write(to: blocker) // the data folder cannot be created
        let failing = Store(local: LocalFile(url: blocker.appendingPathComponent("local.json")))
        failing.data.profile.protein = 165
        check(failing.unsaved && failing.error != nil && failing.data.profile.protein == 165, "failed save keeps the change in memory and reports it")
        failing.error = nil; failing.data.profile.protein = 170
        check(failing.unsaved && failing.error == nil, "repeated failures do not nag")
        try FileManager.default.removeItem(at: blocker)
        failing.retrySave()
        check(!failing.unsaved && Store(local: failing.local).data.profile.protein == 170, "retry writes the latest state")
    }

    section("manual routine and recipe bounds") {
        let heavy = Exercise(name: "Custom lift", muscle: "Back", sets: 3, low: 5, high: 8, weight: 200_000, increment: 5, unit: "lbs", rest: 120, cues: [])
        let fine = Exercise(name: "Custom lift", muscle: "Back", sets: 3, low: 5, high: 8, weight: 100_000, increment: 5, unit: "lbs", rest: 120, cues: [])
        check(!ManualRoutine.valid(heavy) && ManualRoutine.valid(fine), "manual exercise load is bounded")
        var drafts = ManualRoutine.blank()
        drafts[0].exercises = (0..<51).map { Exercise(name: "Lift \($0)", muscle: "Back", sets: 1, low: 5, high: 8, weight: 10, increment: 5, unit: "lbs", rest: 60, cues: []) }
        check(ManualRoutine.build(drafts) == nil, "a manual day cannot exceed what can be saved")
        drafts[0].exercises.removeLast()
        let built = ManualRoutine.build(drafts)
        var d = AppData(); d.customPlan = built
        check(built != nil && BackupValidation.valid(d), "the largest manual day that builds is loadable")
        var recipe = PersonalRecipe(); recipe.name = "Long list"; recipe.ingredients = (0..<1001).map { "i\($0)" }.joined(separator: "\n")
        check(!recipe.valid, "recipe ingredient lines are bounded")
        recipe.ingredients = (0..<1000).map { "i\($0)" }.joined(separator: "\n")
        check(recipe.valid, "recipe at the line limit is valid")
        // Sessions: bounded summaries, including one closed days later with no activity stamp.
        var stale = AppData(); let start = Date(timeIntervalSince1970: 3_000_000)
        stale.active = ActiveSession(day: 4, date: start, sets: [:], cardio: 25)
        let closed = SessionCommit.finish(stale, at: start + 30 * 86_400, energy: 9e12)!
        check(closed.sessions[0].duration == Limits.maxSessionSeconds && closed.sessions[0].activeCalories == nil && BackupValidation.valid(closed), "a session closed weeks later still saves")
        var crafted = AppData(); crafted.sessions = [SessionLog(day: 2, date: start, duration: Int.max, completed: 1, total: 1, cardio: 0)]
        check(!BackupValidation.valid(crafted), "overflowing session totals are rejected")
    }

    try section("personal recipes and exclusions") {
        var curry = PersonalRecipe(); curry.name = "Weeknight curry"; curry.slot = "Dinner"; curry.servings = 2
        curry.ingredients = "400 g chicken thigh\n200 ml coconut milk\n2 tbsp peanut butter"; curry.batchCalories = 1400; curry.batchProtein = 90
        var plain = PersonalRecipe(); plain.name = "Rice and beans"; plain.slot = "Dinner"; plain.servings = 2
        plain.ingredients = "200 g rice\n1 can black beans"; plain.batchCalories = 900; plain.batchProtein = 30

        var prefs = FoodPreferences()
        check(curry.conflicts(prefs).isEmpty && RecipeRules.exclusionNotice(curry.conflicts(prefs)) == nil, "no preferences, no notice")
        prefs.excluded = "peanuts, dairy"
        check(curry.conflicts(prefs) == ["peanuts"], "an excluded ingredient in a personal recipe is found; coconut milk is not dairy")
        check(plain.conflicts(prefs).isEmpty, "a recipe without the excluded food is clear")
        prefs.vegan = true
        check(curry.conflicts(prefs) == ["peanuts", "vegan"], "diet and exclusion conflicts are both reported")
        check(RecipeRules.exclusionNotice(["peanuts", "vegan", "peanuts"]) == "This recipe mentions peanuts, which you chose to avoid, and does not look vegan. Check the ingredients before you eat it.", "notice names each conflict once")
        check(RecipeRules.exclusionNotice(["soy", "egg", "fish"])?.contains("soy, egg and fish") == true, "several exclusions read as a list")
        check(RecipeRules.exclusionNotice(["vegetarian"]) == "This recipe does not look vegetarian. Check the ingredients before you eat it.", "diet-only notice")
        var named = PersonalRecipe(); named.name = "Shrimp tacos"; named.ingredients = "tortillas"
        var seafood = FoodPreferences(); seafood.excluded = "seafood"
        check(named.conflicts(seafood) == ["seafood"], "the recipe name is read too")

        // The rule: a conflicting recipe is only planned after the person confirms.
        let none = RecipeRules.assignment(curry, slot: "Dinner", meals: [], logged: [], prefs: prefs, confirmed: false)
        check(none.result == .needsConfirmation(["peanuts", "vegan"]) && none.meal == nil, "a conflicting recipe waits for confirmation")
        let yes = RecipeRules.assignment(curry, slot: "Dinner", meals: [], logged: [], prefs: prefs, confirmed: true)
        check(yes.result == .added && yes.meal?.name == "Weeknight curry", "a confirmed recipe is added")
        var empty = PersonalRecipe(); empty.name = "Idea"
        check(RecipeRules.assignment(empty, slot: "Dinner", meals: [], logged: [], prefs: prefs, confirmed: true).result == .notReady, "a recipe without nutrition is not ready")

        // Through the real store.
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let store = Store(local: LocalFile(url: folder.appendingPathComponent("Olympus/local.json")))
        let today = Date(); let key = store.key(today)
        store.data.foodPreferences = prefs
        check(store.assignRecipe(curry, slot: "Dinner", date: today) == .needsConfirmation(["peanuts", "vegan"]) && store.data.recipeSelections?[key]?["Dinner"] == nil, "the store does not plan a conflicting recipe unasked")
        check(store.assignRecipe(plain, slot: "Dinner", date: today) == .added && store.data.recipeSelections?[key]?["Dinner"]?.name == "Rice and beans", "a clear recipe is planned in one step")
        check(store.assignRecipe(curry, slot: "Dinner", date: today, confirmed: true) == .added, "confirmation plans the conflicting recipe")
        let dinner = store.meals(today).first { $0.slot == "Dinner" }!
        check(dinner.name == "Weeknight curry" && RecipeRules.exclusionNotice(for: dinner, prefs: prefs)?.contains("peanuts") == true, "the planned recipe carries its notice")
        check(store.meals(today).filter { $0.customID == nil }.allSatisfy { RecipeRules.exclusionNotice(for: $0, prefs: prefs) == nil }, "built-in meals are filtered, not flagged")
        // Preferences changed after planning: the recipe stays (it is the person's choice) and is now flagged.
        store.data.foodPreferences = FoodPreferences()
        check(RecipeRules.exclusionNotice(for: dinner, prefs: store.data.foodPreferences!) == nil, "no notice once the exclusion is lifted")
        var later = FoodPreferences(); later.excluded = "chicken"; store.data.foodPreferences = later
        check(store.meals(today).contains { $0.id == dinner.id } && RecipeRules.exclusionNotice(for: dinner, prefs: later)?.contains("chicken") == true, "a later exclusion flags the planned recipe without removing it")
        store.toggleMeal(dinner, today)
        check(store.assignRecipe(plain, slot: "Dinner", date: today) == .slotLogged, "a logged slot is not replaced")
        check(Store(local: store.local).data.recipeSelections?[key]?["Dinner"]?.name == "Weeknight curry", "the planned recipe is saved")
    }

    section("logged foods and barcode replies") {
        func reply(_ text: String) -> (name: String, kcal: Double, protein: Double)? { FoodLookup.product(Data(text.utf8)) }
        let good = reply(#"{"status":1,"product":{"product_name":"Greek yogurt","nutriments":{"energy-kcal_100g":97,"proteins_100g":9.5,"salt_100g":"n/a"}}}"#)
        check(good?.name == "Greek yogurt" && good?.kcal == 97 && good?.protein == 9.5, "a complete barcode reply is read")
        check(reply(#"{"product":{"product_name":"Cola","nutriments":{"energy-kcal_100g":42,"proteins_100g":0}}}"#)?.protein == 0, "zero is a real reading, not a missing one")
        check(reply(#"{"product":{"product_name":"Mystery","nutriments":{"energy-kcal_100g":97}}}"#) == nil, "a missing nutrient is not read as zero")
        check(reply(#"{"product":{"product_name":"Text","nutriments":{"energy-kcal_100g":"97","proteins_100g":9}}}"#) == nil, "numbers given as text are not trusted")
        check(reply(#"{"product":{"product_name":"Big","nutriments":{"energy-kcal_100g":97000,"proteins_100g":9}}}"#) == nil && reply(#"{"product":{"product_name":"Neg","nutriments":{"energy-kcal_100g":97,"proteins_100g":-3}}}"#) == nil, "implausible values are refused")
        check(reply(#"{"product":{"product_name":"  ","nutriments":{"energy-kcal_100g":97,"proteins_100g":9}}}"#) == nil && reply("not json") == nil && reply(#"{"status":0}"#) == nil && reply("[1,2]") == nil, "unnamed, malformed and empty replies are not found")
        let long = reply(#"{"product":{"product_name":""# + String(repeating: "x", count: 5000) + #"","nutriments":{"energy-kcal_100g":97,"proteins_100g":9}}}"#)
        check(long?.name.count == Limits.maxName, "a very long product name is cut to length")
        check(FoodLookup.product(Data(count: FoodLookup.maxReplyBytes + 1)) == nil, "an oversized reply is not parsed")
        check(FoodLookup.food(name: String(repeating: "y", count: 900), kcal: 100, protein: 10, grams: 100)?.name.count == Limits.maxName, "a typed food name is cut to length")

        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let store = Store(local: LocalFile(url: folder.appendingPathComponent("Olympus/local.json")))
        let today = Date(); let key = store.key(today)
        check(store.addFood(ExtraFood(name: "  " + String(repeating: "z", count: 100_000) + "  ", calories: 200, protein: 10), today) && store.data.extraFoods?[key]?.first?.name.count == Limits.maxName, "a pasted essay as a food name is stored at a sane length")
        check(!store.addFood(ExtraFood(name: "   ", calories: 200, protein: 10), today) && store.data.extraFoods?[key]?.count == 1, "a nameless food is not logged")
        check(!store.addFood(ExtraFood(name: "Typo", calories: 2_000_000, protein: 10), today) && store.data.extraFoods?[key]?.count == 1 && store.error != nil, "an out-of-range food reports that it was not logged")
        store.error = nil
        for i in 1..<Limits.maxFoodsPerDay { store.addFood(ExtraFood(name: "Snack \(i)", calories: 10, protein: 1), today) }
        check(store.data.extraFoods?[key]?.count == Limits.maxFoodsPerDay && !store.addFood(ExtraFood(name: "One more", calories: 10, protein: 1), today), "a day holds a bounded number of extra foods")
        check(store.saveFavorite(ExtraFood(name: String(repeating: "f", count: 999), calories: 100, protein: 5)) && store.data.savedFoods?.first?.name.count == Limits.maxName, "favorites are stored at a sane length")
        check(Store(local: store.local).data.extraFoods?[key]?.count == Limits.maxFoodsPerDay && !store.unsaved, "the full day is on disk")
    }

    section("recipe ingredient amounts") {
        func grams(_ line: String) -> Double? { RecipeIngredientMatch.parse(line).grams }
        func query(_ line: String) -> String { RecipeIngredientMatch.parse(line).query }
        func near(_ value: Double?, _ expected: Double) -> Bool { value.map { abs($0 - expected) < 0.01 } ?? false }
        check(near(grams("1 lb 4 oz ground beef"), 453.59 + 113.40) && query("1 lb 4 oz ground beef") == "ground beef", "pounds and ounces are added together")
        check(near(grams("1 kg 200 g potatoes"), 1200) && query("1 kg 200 g potatoes") == "potatoes", "kilograms and grams are added together")
        check(near(grams("2 lb 3 large onions"), 907.18) && query("2 lb 3 large onions") == "3 large onions", "a count after a weight is not mistaken for more weight")
        check(near(grams("4 oz 2 lb beef"), 113.40), "a larger second weight is not added")
        check(query("1 lb. ground beef") == "ground beef" && query("8 oz. cream cheese") == "cream cheese" && query("200 g of flour") == "flour" && query("2 lbs, chicken thighs") == "chicken thighs", "punctuation after the unit is not searched for")
        check(near(grams("½ lb butter"), 226.80) && near(grams("1½ lb rice"), 680.39) && near(grams("100g oats"), 100) && near(grams("500 mg salt"), 0.5), "fractions, joined units and milligrams")
        check(grams("2 cups rice") == nil && grams("1 tbsp oil") == nil && grams("3 garlic cloves") == nil && grams("12 fl oz milk") == nil && grams("2-3 lb chicken") == nil && grams("1,5 kg flour") == nil, "volumes, counts, ranges and unclear amounts are left for the person to weigh")
        check(query("3 garlic cloves") == "garlic cloves" && query("salt") == "salt", "the search text is the ingredient")

        func note(_ description: String) -> String? {
            var row = RecipeIngredientMatch.parse("200 g rice"); row.selected = USDAFood(fdcId: 1, description: description, dataType: nil, foodNutrients: []); return row.weightNote
        }
        check(note("Rice, white, long-grain, regular, cooked")?.contains("after cooking") == true, "a cooked entry asks for the cooked weight")
        check(note("Rice, white, long-grain, regular, raw, unenriched")?.contains("before cooking") == true && note("Lentils, dry")?.contains("before cooking") == true, "a raw or dry entry asks for the raw weight")
        check(note("Peanuts, all types, dry-roasted, with salt") == nil && note("Olive oil") == nil && note("Strawberries") == nil && RecipeIngredientMatch.parse("200 g rice").weightNote == nil, "no note when the entry does not say, says both, or nothing is chosen")
    }

    section("watch confirmation through the store") {
        let folder = temporaryFolder(); defer { try? FileManager.default.removeItem(at: folder) }
        let store = Store(local: LocalFile(url: folder.appendingPathComponent("Olympus/local.json")))
        let day = Plan.days.first { $0.weekday == 3 }!
        store.start(day)
        let exercise = day.exercises[0], shown = store.data.active!.sets[exercise.id]![0]
        let token = store.data.active!.date.timeIntervalSince1970
        let tap: @MainActor () -> WatchCommand.Outcome = { WatchCommand.confirm(store.data, day: store.activeDay, setID: shown.id.uuidString, session: token, weight: shown.weight, reps: shown.reps) }
        let done: @MainActor () -> Int = { store.data.active!.sets.values.joined().filter(\.done).count }
        if shown.reps > 0, case .save(let id, let set, _) = tap() {
            store.update(id, set)
            check(done() == 1, "one tap on the Watch saves one set")
            check(tap() == .alreadySaved && tap() == .alreadySaved && done() == 1, "the same tap delivered three times still saves one set")
            check(Store(local: store.local).data.active?.sets[exercise.id]?.first?.done == true, "the confirmed set is on disk")
        } else { check(false, "the first set of a started workout can be confirmed from the Watch") }
    }
}
