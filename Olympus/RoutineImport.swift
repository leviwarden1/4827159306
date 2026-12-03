import Foundation

/// Turns a routine someone already follows, pasted as plain text, into a draft week for the routine editor.
///
/// The text is untrusted and only ever read as data: it is size-limited, every number is clamped to the ranges the
/// editor allows, and nothing is saved until the person has looked at the draft and tapped Save in the editor.
/// Lines that are not understood are listed back rather than guessed at.
enum RoutineImport {
    struct Result: Equatable {
        var days: [ManualDay]
        /// Exercises read.
        var exercises: Int
        /// Non-empty lines that were not understood, in order, for the person to check.
        var skipped: [String]
    }
    static let maxCharacters = 20_000
    static let maxLines = 600

    static func parse(_ text: String) -> Result {
        var days = ManualRoutine.blank()
        var current: Int? = nil            // index into `days`
        var numberedDays = 0
        var count = 0, skipped: [String] = []
        let library = ManualRoutine.library

        for raw in String(text.prefix(maxCharacters)).components(separatedBy: .newlines).prefix(maxLines) {
            let line = tidy(raw)
            guard !line.isEmpty else { continue }
            let lower = line.lowercased()
            if let (weekday, title) = dayHeader(lower, original: line, numbered: &numberedDays) {
                current = days.firstIndex { $0.weekday == weekday }
                if let i = current, !title.isEmpty { days[i].name = Limits.name(title) }
                continue
            }
            if ["rest", "rest day", "off", "day off", "recovery", "recovery day"].contains(lower) { continue }
            let i = current ?? 0
            if let sets = setsAndReps(lower) {
                var name = lower.replacingOccurrences(of: String(lower[sets.range]), with: " ")
                if let w = weightRange(lower) { name = name.replacingOccurrences(of: String(lower[w]), with: " ") }
                // Trailing notes ("rest 2 min", "RPE 8") are not part of the name.
                name = name.replacingOccurrences(of: #"\b(rest|tempo|rpe|rir)\b.*$"#, with: " ", options: .regularExpression)
                name = name.replacingOccurrences(of: #"\b(reps?|sets?|each|per side|per hand)\b"#, with: " ", options: .regularExpression)
                name = name.trimmingCharacters(in: CharacterSet(charactersIn: " :,-@.()x")).split(separator: " ").joined(separator: " ")
                guard !name.isEmpty, days[i].exercises.count < 50 else { skipped.append(line); continue }
                let known = library.first { Exercise.nameKey($0.name) == name } ?? library.first { stem(Exercise.nameKey($0.name)) == stem(name) }
                let title = known?.name ?? Limits.name(name.prefix(1).uppercased() + name.dropFirst())
                guard !days[i].exercises.contains(where: { $0.name.lowercased() == title.lowercased() }) else { skipped.append(line); continue }
                let load = weight(lower)
                let seconds = sets.seconds
                let unit = seconds ? "seconds" : (load != nil ? (load!.kilograms ? "kg" : (known?.unit ?? "total lbs")) : (known?.unit ?? "bodyweight"))
                let e = Exercise(name: title, muscle: known?.muscle ?? "Other", sets: sets.sets, low: sets.low, high: sets.high,
                                 weight: Limits.load(load?.value ?? 0) ?? 0, increment: known?.increment ?? (load == nil ? 0 : 5), unit: unit,
                                 rest: known?.rest ?? 90, cues: known?.cues ?? [], uid: known?.uid)
                guard ManualRoutine.valid(e) else { skipped.append(line); continue }
                days[i].exercises.append(e); count += 1
                if days[i].name == "Recovery" { days[i].name = "Workout" }
            } else if let minutes = minutes(lower) {
                days[i].cardio = min(240, days[i].cardio + minutes)
                if days[i].name == "Recovery" { days[i].name = "Cardio" }
            } else {
                skipped.append(line)
            }
        }
        // A session needs room for what was read: roughly the planner's own estimate, within the editor's range.
        for i in days.indices where !days[i].exercises.isEmpty || days[i].cardio > 0 {
            let estimate = days[i].exercises.reduce(0) { $0 + QuickPlan.duration($1) } + days[i].cardio + (days[i].exercises.isEmpty ? 0 : 5)
            days[i].minutes = max(5, min(240, estimate))
        }
        return Result(days: days, exercises: count, skipped: Array(skipped.prefix(50)).map { String($0.prefix(120)) })
    }

    // MARK: Reading one line

    /// Common typography made plain, and list markers removed.
    static func tidy(_ raw: String) -> String {
        var s = raw.replacingOccurrences(of: "×", with: "x").replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-").replacingOccurrences(of: "\t", with: " ")
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.replacingOccurrences(of: #"^([•*\-–]+|\d{1,2}[.)])\s+"#, with: "", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let weekdayNames: [(Int, [String])] = [(2, ["monday", "mon"]), (3, ["tuesday", "tues", "tue"]), (4, ["wednesday", "wed"]), (5, ["thursday", "thurs", "thur", "thu"]), (6, ["friday", "fri"]), (7, ["saturday", "sat"]), (1, ["sunday", "sun"])]

    /// "Monday", "Mon: Push", "Day 2 - Legs". Numbered days fill the week from Monday.
    static func dayHeader(_ lower: String, original: String, numbered: inout Int) -> (Int, String)? {
        guard setsAndReps(lower) == nil else { return nil }
        func title(after length: Int) -> String {
            String(original.dropFirst(length)).trimmingCharacters(in: CharacterSet(charactersIn: " :-,.()"))
        }
        for (weekday, names) in weekdayNames {
            for name in names where lower == name || lower.hasPrefix(name + " ") || lower.hasPrefix(name + ":") || lower.hasPrefix(name + "-") || lower.hasPrefix(name + ",") {
                let rest = title(after: name.count)
                return (weekday, rest.lowercased() == "rest" || rest.lowercased() == "off" ? "" : rest)
            }
        }
        if let r = lower.range(of: #"^(day|workout|session) ?(\d|[a-g])\b"#, options: .regularExpression) {
            guard numbered < 7 else { return nil }
            numbered += 1
            return (CustomPlanner.weekdays[numbered - 1], title(after: lower.distance(from: lower.startIndex, to: r.upperBound)))
        }
        return nil
    }

    /// "3x8", "3 x 8-12", "4 sets of 10", "3x60s".
    static func setsAndReps(_ lower: String) -> (sets: Int, low: Int, high: Int, seconds: Bool, range: Range<String.Index>)? {
        for pattern in [#"(\d{1,2}) ?x ?(\d{1,3})(?: ?(?:-|to) ?(\d{1,3}))? ?(s\b|sec\b|secs\b|seconds\b)?"#, #"(\d{1,2}) ?sets?(?: of| x)? ?(\d{1,3})(?: ?(?:-|to) ?(\d{1,3}))? ?(s\b|sec\b|secs\b|seconds\b)?"#] {
            guard let regex = try? NSRegularExpression(pattern: pattern), let m = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)), let whole = Range(m.range, in: lower) else { continue }
            func number(_ i: Int) -> Int? { Range(m.range(at: i), in: lower).flatMap { Int(lower[$0]) } }
            guard let sets = number(1), let first = number(2) else { continue }
            let low = max(1, min(300, first)), high = max(low, min(300, number(3) ?? first))
            return (max(1, min(10, sets)), low, high, m.range(at: 4).location != NSNotFound, whole)
        }
        return nil
    }

    private static let weightPattern = #"(?:@ ?)?(\d{1,4}(?:\.\d{1,2})?) ?(lbs?|pounds?|kgs?|kilos?)\b|@ ?(\d{1,4}(?:\.\d{1,2})?)"#
    static func weightRange(_ lower: String) -> Range<String.Index>? { lower.range(of: weightPattern, options: .regularExpression) }
    static func weight(_ lower: String) -> (value: Double, kilograms: Bool)? {
        guard let r = weightRange(lower) else { return nil }
        let piece = String(lower[r])
        guard let n = piece.range(of: #"\d{1,4}(?:\.\d{1,2})?"#, options: .regularExpression), let value = Double(piece[n]) else { return nil }
        return (value, piece.contains("kg") || piece.contains("kilo"))
    }

    /// "Run 20 min", "30 minutes bike".
    static func minutes(_ lower: String) -> Int? {
        guard let r = lower.range(of: #"\d{1,3} ?(min|mins|minute|minutes)\b"#, options: .regularExpression), let n = Int(lower[r].prefix { $0.isNumber }), n > 0 else { return nil }
        return min(240, n)
    }

    private static func stem(_ name: String) -> String { name.split(separator: " ").map { $0.count > 3 && $0.hasSuffix("s") ? String($0.dropLast()) : String($0) }.joined(separator: " ").replacingOccurrences(of: "-", with: " ") }
}
