import Foundation

/// Pure, offline changes. Never silently modify a weekly program or a completed workout.
enum QuickPlan {
    static func duration(_ e:Exercise) -> Int { max(2, Int(ceil(Double(e.sets * (e.rest + 45))/60))) }
    static func shorten(_ day:DayPlan, minutes:Int) -> DayPlan {
        guard day.minutes>0 else{return day};let target=max(5,min(day.minutes,minutes)); let cardio=min(day.cardio,day.exercises.isEmpty ? target : target/4)
        var remaining=max(0,target-cardio-5); var list:[Exercise]=[]
        for e in day.exercises { if remaining>=duration(e) {list.append(e);remaining-=duration(e)} else {break} }
        if list.isEmpty, let first=day.exercises.first,remaining>=2 {list=[Exercise(name:first.name,muscle:first.muscle,sets:1,low:first.low,high:first.high,weight:first.weight,increment:first.increment,unit:first.unit,rest:first.rest,cues:first.cues,uid:first.uid)]}
        return DayPlan(weekday:day.weekday,name:day.name+" · Short",location:day.location,symbol:day.symbol,minutes:target,exercises:list,cardio:cardio,note:"Shortened session; warm up first. Time is estimated. "+day.note)
    }
    static func easier(_ day:DayPlan) -> DayPlan {
        guard day.minutes>0 else{return day};let list=day.exercises.map{e in Exercise(name:e.name,muscle:e.muscle,sets:max(1,e.sets-1),low:e.low,high:e.high,weight:e.weight,increment:e.increment,unit:e.unit,rest:e.rest,cues:e.cues,uid:e.uid)}
        return DayPlan(weekday:day.weekday,name:day.name+" · Easy",location:day.location,symbol:day.symbol,minutes:day.minutes,exercises:list,cardio:day.cardio/2,note:"Stop each set with 3–4 reps left; reduce the load as needed. Stop for pain or unusual symptoms.")
    }
    static func alternatives(_ e:Exercise,gear:Set<Equipment>,avoid:Set<String>,existing:Set<String>)->[Exercise] {
        let groups=CustomPlanner.catalog.keys.sorted().compactMap{CustomPlanner.catalog[$0]}.filter{$0.contains(where:{$0.exercise.name==e.name || $0.exercise.muscle==e.muscle})}
        var seen=existing.union(avoid).union([e.name]);return groups.flatMap{$0}.filter{$0.required.isSubset(of:gear) && $0.exercise.muscle==e.muscle && seen.insert($0.exercise.name).inserted}.map(\.exercise).sorted{$0.name<$1.name}
    }
    static func replace(_ day:DayPlan, old:Exercise, new:Exercise)->DayPlan? {
        guard old.muscle==new.muscle,day.exercises.contains(where:{$0.name==old.name}),!day.exercises.contains(where:{$0.name==new.name}) else{return nil}
        let replacement=Exercise(name:new.name,muscle:new.muscle,sets:old.sets,low:new.low,high:new.high,weight:new.weight,increment:new.increment,unit:new.unit,rest:new.rest,cues:new.cues,uid:new.uid)
        return DayPlan(weekday:day.weekday,name:day.name,location:day.location,symbol:day.symbol,minutes:day.minutes,exercises:day.exercises.map{$0.name==old.name ? replacement:$0},cardio:day.cardio,note:day.note)
    }
    static func move(_ day:DayPlan,to weekday:Int)->DayPlan {DayPlan(weekday:weekday,name:day.name,location:day.location,symbol:day.symbol,minutes:day.minutes,exercises:day.exercises,cardio:day.cardio,note:day.note)}
    static func reschedule(_ days:[DayPlan],from:Int,to:Int)->[DayPlan]? {guard from != to,let a=days.first(where:{$0.weekday==from}),let b=days.first(where:{$0.weekday==to}) else{return nil};return days.map{$0.weekday==from ? move(b,to:from):$0.weekday==to ? move(a,to:to):$0}}
    static func home(_ day:DayPlan,preferences:TrainingPreferences,minutes:Int)->DayPlan? {
        guard !day.exercises.isEmpty else{return nil};var p=preferences;p.minutes=max(30,min(90,minutes));p.schedule[day.weekday] = .home
        guard let local=CustomPlanner.build(p).days.first(where:{$0.weekday==day.weekday}),!local.exercises.isEmpty else{return nil}
        return minutes<local.minutes ? shorten(local,minutes:minutes):local
    }
    static func nextIndex(_ day:DayPlan,sets:[String:[LiftSet]])->Int {day.exercises.firstIndex{e in (sets[e.id]?.isEmpty != false) || (sets[e.id] ?? []).contains{!$0.done}} ?? day.exercises.count}
}
struct SavedRoutine: Codable, Identifiable {var id=UUID();var name:String;var plan:PlanResult;var preferences:TrainingPreferences?}
struct ExtraFood: Codable, Identifiable {var id=UUID();var name:String;var calories:Int;var protein:Int;var nutrition:RecipeNutrients? = nil}
struct MealTotals {var calories:Int;var protein:Int
    static func calculate(meals:[Meal],logged:Set<String>,portions:[String:Double],extra:[ExtraFood])->MealTotals {let eaten=meals.filter{logged.contains($0.id)};return MealTotals(calories:eaten.reduce(0){$0+Int((Double($1.calories)*(portions[$1.id] ?? 1)).rounded())}+extra.reduce(0){$0+$1.calories},protein:eaten.reduce(0){$0+Int((Double($1.protein)*(portions[$1.id] ?? 1)).rounded())}+extra.reduce(0){$0+$1.protein})}
}

/// Finish a workout as one logical transaction. This also makes retrying a finished session a no-op.
enum SessionCommit {
    /// A session untouched for this long was abandoned (for example left open overnight).
    static let abandonedAfter: TimeInterval = 3 * 3600
    /// When the session really ended: the moment it is closed, unless it was abandoned, in which case
    /// the last recorded activity. Idle hours are never reported as training time.
    static func closing(_ a: ActiveSession, at end: Date) -> Date {
        guard let last = a.lastActivity, last >= a.date, last <= end, end.timeIntervalSince(last) > abandonedAfter else { return end }
        return last
    }
    /// Nothing has been recorded in this session yet, so dropping it loses nothing.
    static func untouched(_ a: ActiveSession) -> Bool { a.cardio == 0 && !a.sets.values.contains { $0.contains(where: \.done) } }
    static func finish(_ original: AppData, at end: Date, energy: Double?) -> AppData? {
        guard let a = original.active else { return nil }
        var result = original
        let end = closing(a, at: end)
        let all = a.sets.values.flatMap { $0 }
        let adjusted = a.snapshot?.name.contains(" · Easy") == true || a.snapshot?.name.contains(" · Short") == true
        let planned = a.snapshot?.exercises ?? original.customPlan?.days.first(where: { $0.weekday == a.day })?.exercises ?? Plan.days.first(where: { $0.weekday == a.day })?.exercises ?? []
        for name in a.sets.keys.sorted() {
            guard let sets = a.sets[name], sets.contains(where: \.done) else { continue }
            result.logs.append(ExerciseLog(exercise: name, date: end, sets: sets, excludeFromProgression: adjusted ? true : nil, unit: planned.first(where: { $0.id == name })?.unit, key: planned.first(where: { $0.id == name })?.key))
        }
        result.sessions.append(SessionLog(day: a.day, date: a.date, duration: min(Limits.maxSessionSeconds, max(0, Int(end.timeIntervalSince(a.date)))), completed: all.filter(\.done).count, total: all.count, cardio: a.cardio, name: a.snapshot?.name ?? original.customPlan?.days.first(where: { $0.weekday == a.day })?.name ?? Plan.days.first(where: { $0.weekday == a.day })?.name, activeCalories: energy.flatMap { $0.isFinite && (0...Limits.maxEnergy).contains($0) ? $0 : nil }, activity: a.activity, adHoc: a.adHoc))
        result.active = nil
        return result
    }
}

/// Coaching heuristics, not a diagnosis, readiness score, or automatic prescription.
enum TrainingInsight {
    static func plateau(_ logs: [ExerciseLog], exercise: String, unit: String? = nil) -> Bool {
        let wanted = Exercise.nameKey(exercise)
        return plateau(logs, key: wanted, unit: unit)
    }
    static func plateau(_ logs: [ExerciseLog], key: String, unit: String? = nil) -> Bool {
        let eligible = logs.filter { $0.historyKey == key && (unit == nil || $0.unit == nil || $0.unit == unit) && $0.excludeFromProgression != true && !$0.sets.isEmpty && $0.sets.allSatisfy(\.done) }.sorted { $0.date < $1.date }
        let recent = Array(eligible.suffix(3))
        guard recent.count == 3, Set(recent.map(\.date)).count == 3 else { return false }
        guard let first = recent.first?.sets.first, first.weight > 0, recent.allSatisfy({ $0.sets.count == recent[0].sets.count && $0.sets.allSatisfy { abs($0.weight - first.weight) < 0.001 } }) else { return false }
        let reps = recent.map { $0.sets.reduce(0) { $0 + $1.reps } }
        return reps[1] <= reps[0] && reps[2] <= reps[1]
    }
    static func recovery(_ c: CheckIn, recorded: Date?, now: Date) -> Bool {
        guard let recorded, recorded <= now, now.timeIntervalSince(recorded) <= 86400 else { return false }
        return c.sleep < 7 || c.energy <= 2 || c.soreness >= 4
    }
}

/// Partial nutrient coverage is explicitly reported, never presented as complete intake.
struct NutrientCoverage {
    let known: Double; let covered: Int; let entries: Int
    var complete: Bool { entries > 0 && covered == entries }
}
enum DailyNutrients {
    static func calculate(meals: [Meal], logged: Set<String>, portions: [String:Double], extra: [ExtraFood]) -> [String:NutrientCoverage] {
        let records = meals.filter { logged.contains($0.id) }.map { meal -> RecipeNutrients in
            var n = meal.nutrition?.scaled(portions[meal.id] ?? 1) ?? RecipeNutrients()
            n.values["Calories"] = Double(meal.calories) * (portions[meal.id] ?? 1)
            n.values["Protein"] = Double(meal.protein) * (portions[meal.id] ?? 1)
            return n
        } + extra.map { item -> RecipeNutrients in
            var n = item.nutrition ?? RecipeNutrients(); n.values["Calories"] = Double(item.calories); n.values["Protein"] = Double(item.protein); return n
        }
        return Dictionary(uniqueKeysWithValues: RecipeNutrients.keys.map { key in
            let values = records.compactMap { $0.values[key] }.filter { $0.isFinite && $0 >= 0 }
            return (key,NutrientCoverage(known: values.reduce(0,+), covered: values.count, entries: records.count))
        })
    }
}

struct LocalCoachMessage: Codable, Identifiable { var id = UUID(); var user: Bool; var text: String; var topic: String? = nil }
enum CoachMemory {
    static func bounded(_ messages: [LocalCoachMessage]) -> [LocalCoachMessage] {
        messages.suffix(40).map { m in var copy=m; copy.text=String(m.text.prefix(4000)); if let topic=m.topic, Evidence.get(topic)==nil { copy.topic=nil }; return copy }
    }
}
