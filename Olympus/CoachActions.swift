import Foundation

// Coach actions (2.3). Pure and offline, so they run in the portable test suite.
//
// The coach understands a small set of plain requests without any AI, turns each into a proposal built by the
// validated planners, shows exactly what would change, and applies it only when the person says so. Every applied
// change can be undone. Nothing here can touch logged history or an active workout.

/// What a person asked for.
enum CoachRequest: Equatable {
    /// A question answered from the reviewed library. The value is a topic id.
    case research(String)
    case shorter(Int)
    case home(Int?)
    case easier
    case rest
    case focus(MuscleFocus)
    /// Replace one of today’s exercises with another for the same muscle. The value is the exercise’s name in
    /// today’s session, or empty when the person did not say which.
    case swap(String)
    /// Put today back to the planned session.
    case restore
    case declined(CoachDecline)
    case unknown
}

/// Requests the coach does not act on, whatever the wording.
enum CoachDecline: Equatable {
    case medical, dieting, minor
    var message: String {
        switch self {
        case .medical: return "I can’t advise on pain, injury or medical conditions. Please check with a qualified professional. If it helps, I can make today easier or switch it to a rest day."
        case .dieting: return "I don’t set weight-loss targets or restrictive diets. Your nutrition targets are flexible estimates you can change under Coach, and a registered dietitian can give individual advice."
        case .minor: return "Olympus coaching is written for adults. Please plan training with a parent, coach or doctor."
        }
    }
}

enum CoachParser {
    static let help = "I can change today’s workout (shorter, easier, at home, a rest day, or swap an exercise), give a muscle group more attention, or answer training questions from the reviewed research library."

    /// Understand a typed request. Free text is untrusted: it can only ever select one of the fixed requests above.
    static func parse(_ raw: String, exercises: [String] = []) -> CoachRequest {
        let text = normalise(raw)
        guard !text.isEmpty else { return .unknown }
        let words = Set(text.split(separator: " ").map(String.init))
        func has(_ phrases: String...) -> Bool { phrases.contains { phrase in phrase.contains(" ") ? text.contains(phrase) : words.contains(phrase) } }

        // Safety comes before everything else, so no phrasing can turn these into a plan change.
        let figurative = has("gains", "progress", "growth", "results", "muscle")
        if has("pain", "painful", "hurts", "hurting", "injury", "injured", "injure", "dizzy", "faint", "fainted", "numb", "numbness", "tingling", "swelling", "swollen",
               "surgery", "pregnant", "pregnancy", "medication", "diagnose", "diagnosis", "sprain", "sprained", "fracture", "torn", "tear", "chest pain", "herniated", "concussion")
            || (has("hurt") && !figurative) { return .declined(.medical) }
        if let age = statedAge(text), age < 18 { return .declined(.minor) }
        if has("crash diet", "starve", "starving", "fasting", "skip meals", "detox", "cleanse", "lose weight fast", "lose weight quickly", "cut calories", "water fast")
            || text.range(of: #"lose \d+ ?(lb|lbs|pounds|kg|kilos|kilograms|stone)"#, options: .regularExpression) != nil { return .declined(.dieting) }

        let topic = researchTopic(text, words)
        let question = raw.contains("?") || ["why", "does", "do", "is", "are", "will", "should", "how", "what", "which", "can"].contains(text.split(separator: " ").first.map(String.init) ?? "")
        let asksForChange = has("make", "give", "change", "set", "shorten", "switch", "swap", "need", "want", "plan", "i only have", "today")
        if question, let topic, !asksForChange { return .research(topic) }

        if has("undo", "revert", "restore", "original", "back to my plan", "back to normal", "reset today", "planned session") { return .restore }
        if has("rest day", "day off", "skip today", "skip my workout", "skip the workout", "no workout today", "take today off", "recovery day", "rest today") { return .rest }
        if has("swap", "replace", "instead of", "dont like", "cant do", "different exercise", "alternative", "switch out", "substitute", "something else") {
            return .swap(exercise(named: words, in: exercises) ?? "")
        }
        let minutes = statedMinutes(text)
        if has("at home", "home workout", "from home", "no gym", "skip the gym", "without the gym", "cant get to the gym", "gym is closed", "train home", "home today") {
            return .home(minutes.map(clamp))
        }
        if minutes != nil || has("short", "shorter", "quick", "quicker", "less time", "not much time", "in a hurry", "only have", "pressed for time", "busy") {
            return .shorter(clamp(minutes ?? 30))
        }
        if has("easier", "easy", "tired", "exhausted", "sore", "lighter", "light day", "low energy", "no energy", "deload", "worn out", "fatigued", "didnt sleep", "slept badly", "bad sleep", "stressed") {
            return .easier
        }
        if has("more", "focus", "attention", "prioritise", "prioritize", "priority", "bigger", "grow", "build", "emphasise", "emphasize", "lagging", "weak", "improve", "work on", "extra"),
           let muscle = muscle(text, words) { return .focus(muscle) }
        if let topic { return .research(topic) }
        return .unknown
    }

    static func clamp(_ minutes: Int) -> Int { max(20, min(90, minutes)) }

    /// The exercise in today’s session that the words most plainly refer to ("the push-ups" → "Push-up").
    static func exercise(named words: Set<String>, in exercises: [String]) -> String? {
        func stem(_ w: String) -> String { w.count > 3 && w.hasSuffix("s") ? String(w.dropLast()) : w }
        let said = Set(words.map(stem))
        let scored = exercises.map { name -> (name: String, hit: Int, share: Double) in
            let parts = normalise(name).split(separator: " ").map { stem(String($0)) }
            let hit = parts.filter(said.contains).count
            return (name, hit, parts.isEmpty ? 0 : Double(hit) / Double(parts.count))
        }
        return scored.filter { $0.hit > 0 && $0.share >= 0.5 }.max { ($0.share, $0.hit) < ($1.share, $1.hit) }?.name
    }

    static func normalise(_ raw: String) -> String {
        let lowered = String(raw.prefix(500)).lowercased().replacingOccurrences(of: "’", with: "").replacingOccurrences(of: "'", with: "")
        let kept = lowered.map { $0.isLetter || $0.isNumber ? $0 : " " }
        return String(kept).split(separator: " ").joined(separator: " ")
    }

    static func statedMinutes(_ text: String) -> Int? {
        if let r = text.range(of: #"\d{1,3} ?(min|mins|minute|minutes)\b"#, options: .regularExpression) {
            return Int(text[r].prefix { $0.isNumber })
        }
        if text.contains("half an hour") || text.contains("half hour") { return 30 }
        if text.contains("an hour") || text.contains("one hour") || text.contains("1 hour") { return 60 }
        return nil
    }

    static func statedAge(_ text: String) -> Int? {
        // "I'm 15" is an age; "I'm 15 minutes away" is not.
        for pattern in [#"\b(im|i am) (\d{1,2})\b(?! ?(min|mins|minute|minutes|lb|lbs|kg|reps|sets|days|weeks|hours|percent))"#, #"\b(\d{1,2}) (years old|year old|yo)\b"#] {
            if let r = text.range(of: pattern, options: .regularExpression), let n = Int(text[r].filter(\.isNumber)) { return n }
        }
        return nil
    }

    static func muscle(_ text: String, _ words: Set<String>) -> MuscleFocus? {
        let table: [(MuscleFocus, [String])] = [
            (.abs, ["abs", "ab", "core", "six pack", "sixpack", "midsection"]), (.chest, ["chest", "pecs", "pec"]),
            (.shoulders, ["shoulders", "shoulder", "delts", "delt", "deltoids"]), (.biceps, ["biceps", "bicep"]), (.triceps, ["triceps", "tricep"]),
            (.grip, ["forearms", "forearm", "grip"]), (.arms, ["arms", "arm"]), (.glutes, ["glutes", "glute", "butt", "booty"]),
            (.hamstrings, ["hamstrings", "hamstring", "hams"]), (.quads, ["quads", "quad", "quadriceps", "thighs"]), (.calves, ["calves", "calf"]),
            (.legs, ["legs", "leg", "lower body"]), (.back, ["back", "lats", "lat"])]
        return table.first { _, names in names.contains { $0.contains(" ") ? text.contains($0) : words.contains($0) } }?.0
    }

    /// The reviewed topic a question is about, most specific first. Only ids that exist in `Evidence.library` are returned.
    static func researchTopic(_ text: String, _ words: Set<String>) -> String? {
        func has(_ phrases: String...) -> Bool { phrases.contains { $0.contains(" ") ? text.contains($0) : words.contains($0) } }
        let id: String?
        if has("lateral raise", "lateral raises") { id = "lateral" }
        else if (has("overhead") && has("triceps", "tricep")) || has("triceps extension", "triceps extensions") { id = "triceps" }
        else if has("leg curl", "leg curls") { id = "hamstrings" }
        else if has("calf raise", "calf raises") { id = "calves" }
        else if has("visible abs", "six pack", "sixpack", "belly fat", "spot reduce", "spot reduction", "stomach fat") { id = "abs" }
        else if has("recomp", "recomposition", "body recomposition") || (has("fat") && has("muscle") && has("lose", "losing", "burn", "burning", "drop", "shed") && has("build", "building", "gain", "gaining", "add")) { id = "recomposition" }
        else if has("women", "woman", "female", "females", "bulky") { id = "sex" }
        else if has("runner", "runners", "running economy", "endurance athlete", "endurance athletes") || (has("running") && has("strength", "lifting", "weights")) { id = "running" }
        else if has("creatine", "supplement", "supplements", "preworkout", "pre workout", "caffeine", "bcaa", "bcaas") { id = "supplements" }
        else if has("protein") { id = "protein" }
        else if has("calories", "calorie", "tdee", "bmr", "maintenance", "energy estimate") { id = "energy" }
        else if has("failure", "reps in reserve", "rir", "how hard") { id = "effort" }
        else if has("how many sets", "sets per week", "volume", "frequency", "how often", "how many days") { id = "volume" }
        else if has("cardio", "concurrent", "interference") && has("muscle", "gains", "growth", "strength", "interfere", "interference", "affect", "kill", "hurt", "lifting", "concurrent") { id = "cardio" }
        else if has("cardio", "aerobic", "heart health", "150 minutes", "guidelines", "walking") { id = "health" }
        else if has("build muscle", "muscle growth", "hypertrophy", "get stronger", "progressive overload", "gain muscle") { id = "training" }
        else { id = nil }
        return id.flatMap { Evidence.get($0)?.id }
    }
}

/// A change the coach is offering. Nothing happens until it is applied.
struct CoachProposal {
    enum Scope: Equatable { case today, program }
    let scope: Scope
    let title: String
    /// What would change, one plain line each. Never empty.
    let changes: [String]
    /// The session for today. Nil with `.today` scope means "remove today’s change and use the plan".
    var day: DayPlan? = nil
    var plan: PlanResult? = nil
    var preferences: TrainingPreferences? = nil
}

/// The few fields a coach change can touch, as they were before it. Restoring them leaves all history alone.
struct CoachUndo {
    let label: String
    let dayOverrides: [String: DayPlan]?
    let customPlan: PlanResult?
    let trainingPreferences: TrainingPreferences?
}

enum CoachOutcome {
    case proposal(CoachProposal)
    case answer(ResearchNote)
    case message(String)
}

enum CoachActions {
    static let busy = "Finish or save your current workout first. Nothing was changed."

    /// Turn a request into a proposal, an answer or an explanation. `today` is the session currently shown for
    /// today and `planned` is the one in the weekly plan (they differ when today was already changed).
    static func respond(_ request: CoachRequest, data: AppData, today: DayPlan, planned: DayPlan) -> CoachOutcome {
        switch request {
        case .research(let id):
            guard let note = Evidence.get(id) else { return .message(CoachParser.help) }
            return .answer(note)
        case .declined(let why): return .message(why.message)
        case .unknown: return .message(CoachParser.help)
        default: break
        }
        guard data.active == nil else { return .message(busy) }
        switch request {
        case .shorter(let minutes):
            guard today.minutes > 0 else { return .message("Today is a rest day, so there is nothing to shorten.") }
            guard minutes < today.minutes else { return .message("Today’s session is already about \(today.minutes) minutes.") }
            return proposal("Shorter session · \(minutes) min", from: today, to: QuickPlan.shorten(today, minutes: minutes))
        case .home(let minutes):
            guard today.minutes > 0, !today.exercises.isEmpty else { return .message("There is no strength session today to move home.") }
            guard let preferences = data.trainingPreferences else { return .message("Build your program first, so I know what equipment you have at home.") }
            if today.location == "Home", minutes == nil || minutes! >= today.minutes { return .message("Today’s session is already at home.") }
            guard let day = QuickPlan.home(today, preferences: preferences, minutes: minutes ?? today.minutes) else { return .message("I couldn’t build a home session from your equipment. Check your home equipment under Train.") }
            return proposal("Train at home today", from: today, to: day)
        case .easier:
            guard today.minutes > 0 else { return .message("Today is already a rest day.") }
            return proposal("Easier session", from: today, to: QuickPlan.easier(today))
        case .rest:
            guard today.minutes > 0 else { return .message("Today is already a rest day.") }
            let rest = DayPlan(weekday: today.weekday, name: "Recovery", location: "Home", symbol: "moon", minutes: 0, exercises: [], cardio: 0, note: "Optional comfortable walk.")
            return proposal("Rest day today", from: today, to: rest)
        case .swap(let name):
            guard !today.exercises.isEmpty else { return .message("There are no exercises in today’s session to swap.") }
            guard let old = today.exercises.first(where: { $0.name == name }) else {
                return .message("Which exercise? Today has: " + today.exercises.map(\.name).joined(separator: ", ") + ". For example, say “swap \(today.exercises[0].name)”.")
            }
            guard let preferences = data.trainingPreferences else { return .message("Build your program first, so I know what equipment you have.") }
            let gear = today.location == "Gym" ? preferences.gym : preferences.home
            let options = QuickPlan.alternatives(old, gear: gear, avoid: preferences.avoid, existing: Set(today.exercises.map(\.name)))
            guard let new = options.first, let day = QuickPlan.replace(today, old: old, new: new) else { return .message("I don’t have another \(old.muscle.lowercased()) exercise that fits your equipment. You can add your own under Train.") }
            return .proposal(CoachProposal(scope: .today, title: "Swap \(old.name)", changes: ["\(old.name) → \(new.name)", "Same muscle (\(old.muscle.lowercased())), same number of sets."], day: day))
        case .restore:
            guard today != planned else { return .message("Today is already your planned session.") }
            let lines = dayChanges(from: today, to: planned)
            return .proposal(CoachProposal(scope: .today, title: "Back to your planned session", changes: lines.isEmpty ? ["Uses \(planned.name) as planned."] : lines, day: nil))
        case .focus(let muscle):
            guard let preferences = data.trainingPreferences, let current = data.customPlan else { return .message("Build your program first, then I can give \(muscle.rawValue.lowercased()) more attention.") }
            guard current.manual != true else { return .message("You built this routine yourself, so I won’t rebuild it. You can add exercises to any day under Train.") }
            guard !(preferences.focusMuscles ?? []).contains(muscle) else { return .message("\(muscle.rawValue) is already a priority in your program.") }
            let updated = CoachRules.adjusted(preferences, focus: muscle)
            let plan = CustomPlanner.build(updated)
            let lines = weekChanges(from: current.days, to: plan.days)
            guard !lines.isEmpty else { return .message("Your program already gives \(muscle.rawValue.lowercased()) as much as your schedule and equipment allow.") }
            return .proposal(CoachProposal(scope: .program, title: "More \(muscle.rawValue.lowercased()) work", changes: lines + plan.warnings, plan: plan, preferences: updated))
        default: return .message(CoachParser.help)
        }
    }

    private static func proposal(_ title: String, from old: DayPlan, to new: DayPlan) -> CoachOutcome {
        let lines = dayChanges(from: old, to: new)
        guard !lines.isEmpty else { return .message("That would not change today’s session.") }
        return .proposal(CoachProposal(scope: .today, title: title, changes: lines, day: new))
    }

    /// Plain-language differences between two versions of one day.
    static func dayChanges(from old: DayPlan, to new: DayPlan) -> [String] {
        var lines: [String] = []
        if new.minutes == 0, old.minutes > 0 { return ["No workout today. \(new.note)"] }
        if old.minutes != new.minutes { lines.append("About \(old.minutes) min → \(new.minutes) min") }
        if old.location != new.location { lines.append("\(old.location) → \(new.location)") }
        let before = Dictionary(old.exercises.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let after = Dictionary(new.exercises.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let removed = old.exercises.filter { after[$0.key] == nil }.map(\.name)
        let added = new.exercises.filter { before[$0.key] == nil }.map(\.name)
        if !removed.isEmpty { lines.append("Leaves out: " + removed.joined(separator: ", ")) }
        if !added.isEmpty { lines.append("Adds: " + added.joined(separator: ", ")) }
        for e in new.exercises { if let was = before[e.key], was.sets != e.sets { lines.append("\(e.name): \(was.sets) → \(e.sets) \(e.sets == 1 ? "set" : "sets")") } }
        if old.cardio != new.cardio { lines.append("Cardio: \(old.cardio) → \(new.cardio) min") }
        // The same exercises in a different order: a priority is trained earlier, while fresh.
        let shared = new.exercises.filter { before[$0.key] != nil }, sharedBefore = old.exercises.filter { after[$0.key] != nil }
        let earlier = shared.enumerated().filter { index, e in (sharedBefore.firstIndex { $0.key == e.key } ?? index) > index }.map(\.element.name)
        if !earlier.isEmpty { lines.append("Earlier in the session: " + earlier.joined(separator: ", ")) }
        return lines
    }

    /// Plain-language differences between two weeks, one line per day that changes.
    static func weekChanges(from old: [DayPlan], to new: [DayPlan]) -> [String] {
        let symbols = Calendar.current.weekdaySymbols
        return new.compactMap { day -> String? in
            guard let was = old.first(where: { $0.weekday == day.weekday }) else { return nil }
            let parts = dayChanges(from: was, to: day)
            guard !parts.isEmpty, (1...7).contains(day.weekday) else { return nil }
            return symbols[day.weekday - 1] + ": " + parts.joined(separator: "; ")
        }
    }

    /// Apply an approved proposal. Returns what is needed to undo it, or nil when nothing was changed.
    static func apply(_ proposal: CoachProposal, to data: inout AppData, key: String, weekday: Int) -> CoachUndo? {
        guard data.active == nil, DayKey.valid(key) else { return nil }
        let undo = CoachUndo(label: proposal.title, dayOverrides: data.dayOverrides, customPlan: data.customPlan, trainingPreferences: data.trainingPreferences)
        switch proposal.scope {
        case .today:
            if let day = proposal.day {
                var all = data.dayOverrides ?? [:]; all[key] = QuickPlan.move(day, to: weekday); data.dayOverrides = all
            } else {
                data.dayOverrides?.removeValue(forKey: key)
            }
        case .program:
            guard let plan = proposal.plan, let preferences = proposal.preferences else { return nil }
            data.customPlan = plan; data.trainingPreferences = preferences
            data.dayOverrides?.removeValue(forKey: key)
        }
        return undo
    }

    /// Put back exactly what the coach changed. Logs, sessions and meals made since are untouched.
    @discardableResult static func undo(_ undo: CoachUndo, in data: inout AppData) -> Bool {
        guard data.active == nil else { return false }
        data.dayOverrides = undo.dayOverrides; data.customPlan = undo.customPlan; data.trainingPreferences = undo.trainingPreferences
        return true
    }
}
