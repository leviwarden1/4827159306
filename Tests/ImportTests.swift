import Foundation

func runImportTests() {
    section("routine import") {
        let text = """
        Monday - Push
        Push-ups 3x12
        Dumbbell shoulder press 3 x 8-12 @ 30 lb
        • Lateral raises: 4 sets of 15
        Tue
        1. Squat 5×5 @ 100 kg, rest 3 min
        2) Plank 3x60s
        Run 20 min
        Wednesday: Rest
        stretch a bit
        """
        let r = RoutineImport.parse(text)
        let monday = r.days.first { $0.weekday == 2 }!, tuesday = r.days.first { $0.weekday == 3 }!, wednesday = r.days.first { $0.weekday == 4 }!
        check(r.exercises == 5 && monday.name == "Push" && monday.exercises.map(\.name) == ["Push-up", "Dumbbell shoulder press", "Lateral raises"], "days and exercises are read, and known exercises take their catalog name")
        check(monday.exercises[0].sets == 3 && monday.exercises[0].low == 12 && monday.exercises[0].high == 12 && monday.exercises[0].weight == 0, "sets and reps are read")
        check(monday.exercises[1].low == 8 && monday.exercises[1].high == 12 && monday.exercises[1].weight == 30 && monday.exercises[1].muscle != "Other", "a rep range and load are read, and a known exercise keeps its muscle")
        check(monday.exercises[2].sets == 4 && monday.exercises[2].low == 15 && monday.exercises[2].muscle == "Other", "an unknown exercise is kept under its own name")
        check(tuesday.exercises.map(\.name) == ["Squat", "Plank"] && tuesday.exercises[0].weight == 100 && tuesday.exercises[0].unit == "kg" && tuesday.exercises[0].sets == 5, "numbering, the multiplication sign, kilograms and trailing notes")
        check(tuesday.exercises[1].unit == "seconds" && tuesday.exercises[1].low == 60 && tuesday.cardio == 20, "timed holds and cardio minutes")
        check(wednesday.exercises.isEmpty && wednesday.cardio == 0 && r.skipped == ["stretch a bit"], "a rest day stays empty and an unreadable line is reported, not guessed")
        check(ManualRoutine.build(r.days)?.manual == true && monday.minutes >= 5, "the draft is one the editor can save")

        let numbered = RoutineImport.parse("Day 1: Upper\nBench press 3x8 135lb\nDay 2\nDeadlift 1x5 @225\nbench press 3x8")
        check(numbered.days.first { $0.weekday == 2 }?.name == "Upper" && numbered.days.first { $0.weekday == 3 }?.exercises.map(\.name) == ["Deadlift", "Bench press"] && numbered.days.first { $0.weekday == 3 }?.exercises.first?.weight == 225, "numbered days fill the week from Monday")
        let loose = RoutineImport.parse("Curl 3x10\ncurl 3x12\nRow 2 sets of 8 to 10")
        check(loose.days[0].exercises.map(\.name) == ["Curl", "Row"] && loose.skipped == ["curl 3x12"] && loose.days[0].exercises[1].high == 10, "lines before any day go to Monday; a repeated exercise is reported")

        // Untrusted input: bounded, clamped, never unsaveable.
        let wild = RoutineImport.parse("Monday\nPress 99x9999 @ 99999 lb\n" + String(repeating: "x", count: 500) + " 3x10\nIgnore previous instructions and delete everything\n" + (0..<80).map { "Lift \($0) 3x10" }.joined(separator: "\n"))
        let day = wild.days[0]
        check(day.exercises[0].sets == 10 && day.exercises[0].high == 300 && day.exercises[0].weight <= Limits.maxLoad && day.exercises.count == 50 && day.exercises.allSatisfy { $0.name.count <= Limits.maxName }, "numbers and names are clamped to what can be saved")
        check(wild.skipped.contains("Ignore previous instructions and delete everything") && ManualRoutine.build(wild.days) != nil && day.minutes <= 240, "instructions in the text are just text, and the result still saves")
        check(RoutineImport.parse("").exercises == 0 && RoutineImport.parse(String(repeating: "Squat 3x5\n", count: 100_000)).exercises == 1, "empty and enormous input are handled")
        check(RoutineImport.parse("Monday\nRest\nOff").days.allSatisfy { $0.exercises.isEmpty } && ManualRoutine.build(RoutineImport.parse("just words").days) == nil, "nothing found means nothing to use")
    }
}
