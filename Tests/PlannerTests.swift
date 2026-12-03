import Foundation

/// Onboarding edge cases (HANDOFF P0 item 4), checked as invariants over many combinations rather than a few examples:
/// whatever a person asks for, nothing is silently dropped, nothing needs equipment they do not have, and the result can be saved.
func runPlannerTests() {
    section("planner: requested frequencies") {
        var combos = 0, problems: [String] = []
        func flag(_ s: String) { if problems.count < 5 { problems.append(s) } }
        let gearSets: [Set<Equipment>] = [[], [.dumbbells], [.bands], Set(Equipment.allCases)]
        for goal in PrimaryGoal.allCases { for minutes in [20, 45, 90] { for beginner in [true, false] {
        for lifts in 0...6 { for cardio in 0...6 { for placement in [CardioPlacement.automatic, .together, .separate] { for gear in gearSets {
            var p = TrainingPreferences(); p.primaryGoal = goal; p.minutes = minutes; p.beginner = beginner; p.home = gear; p.gym = gear
            p = CustomPlanner.frequency(p, lifts: lifts, cardio: cardio, gym: lifts / 2, placement: placement)
            let plan = CustomPlanner.build(p); combos += 1
            let tag = "\(goal.rawValue) \(minutes)min L\(lifts) C\(cardio) \(placement) gear\(gear.count)"
            if plan.days.filter({ !$0.exercises.isEmpty }).count != lifts { flag("lifting days dropped: " + tag) }
            if plan.days.filter({ $0.cardio > 0 }).count != cardio { flag("cardio sessions dropped: " + tag) }
            if Set(plan.days.map(\.weekday)) != Set(1...7) { flag("not seven days: " + tag) }
            if !plan.days.contains(where: { $0.minutes == 0 }) { flag("no recovery day: " + tag) }
            for d in plan.days {
                if d.minutes > minutes { flag("longer than asked: " + tag) }
                if Set(d.exercises.map(\.key)).count != d.exercises.count { flag("repeated exercise: " + tag) }
                let dayGear = d.location == "Gym" ? p.gym : p.home
                for e in d.exercises {
                    let needs = CustomPlanner.catalog.values.joined().first { $0.exercise.name == e.name }?.required
                    if needs == nil || !needs!.isSubset(of: dayGear) { flag("\(e.name) needs equipment not available: " + tag) }
                }
            }
            var data = AppData(); data.customPlan = plan; data.trainingPreferences = p
            if !BackupValidation.valid(data) { flag("cannot be saved: " + tag) }
        }}}}}}}
        check(problems.isEmpty, "every requested combination is honoured (\(combos) plans)" + (problems.isEmpty ? "" : ": " + problems.joined(separator: " | ")))
        check(combos > 20_000, "the sweep covers goals, session lengths, experience, frequencies, placements and equipment")
    }

    section("planner: exact days and sport") {
        let kinds: [TrainingDay] = [.home, .gym, .cardio, .rest]
        var problems: [String] = [], schedules = 0
        func flag(_ s: String) { if problems.count < 5 { problems.append(s) } }
        // Every third of the 16,384 possible exact-day weeks, with no equipment and a 20-minute limit: the hardest case.
        for code in stride(from: 0, to: 16_384, by: 3) {
            var p = TrainingPreferences(); p.primaryGoal = .hybrid; p.minutes = 20; p.home = []; p.gym = []; p.cardioPlacement = .manual; p.mixedCardioDays = []
            var c = code; for d in CustomPlanner.weekdays { p.schedule[d] = kinds[c % 4]; c /= 4 }
            let plan = CustomPlanner.build(p); schedules += 1
            for d in plan.days {
                switch p.schedule[d.weekday] ?? .rest {
                case .home, .gym: if d.exercises.isEmpty { flag("a chosen lifting day is empty (\(code))") }
                case .cardio: if d.cardio == 0 || !d.exercises.isEmpty { flag("a chosen cardio day is wrong (\(code))") }
                case .rest: if d.minutes != 0 { flag("a chosen rest day has training (\(code))") }
                }
            }
            if CustomPlanner.weekdays.allSatisfy({ p.schedule[$0] != .rest }), !plan.warnings.contains(where: { $0.lowercased().contains("recover") || $0.lowercased().contains("rest") }) { flag("seven training days with no recovery warning (\(code))") }
        }
        check(problems.isEmpty, "exact days are kept as chosen (\(schedules) weeks)" + (problems.isEmpty ? "" : ": " + problems.joined(separator: " | ")))

        var unexplained: [String] = []
        for sport in Sport.allCases {
            var p = TrainingPreferences(); p.primaryGoal = .muscle
            p = CustomPlanner.frequency(p, lifts: 4, cardio: 2, gym: 0, placement: .automatic)
            p.sports = [SportPractice(sport: sport, days: Set(p.liftingWeekdays.prefix(2)), minutes: 90, demanding: true)]
            let plan = CustomPlanner.build(p)
            let explained = plan.warnings.contains { let w = $0.lowercased(); return w.contains("practice") || w.contains("sport") || w.contains(sport.rawValue.lowercased()) }
            if !explained || plan.days.filter({ !$0.exercises.isEmpty }).count != 4 { unexplained.append(sport.rawValue) }
        }
        check(unexplained.isEmpty, "hard practice on a lifting day is explained and no session is dropped" + (unexplained.isEmpty ? "" : ": " + unexplained.joined(separator: ", ")))
    }
}
