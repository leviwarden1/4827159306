import XCTest

/// Runs Olympus in the simulator the way a person would use it, saving a screenshot and the accessibility
/// tree of each screen. This is how Olympus is looked at without a Mac or a device: the cloud build uploads
/// the screenshots. Tests run in name order; `test1` leaves a saved program behind that `test2` reuses.
final class WalkthroughTests: XCTestCase {
    private let app = XCUIApplication()
    private var prefix = ""
    private var index = 0
    private var notes: [String] = []
    private var passed = Set<String>()
    private let started = Date()
    private let folder = ProcessInfo.processInfo.environment["SHOT_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }

    override func setUp() { continueAfterFailure = true }
    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        let summary = notes.joined(separator: "\n")
        add(XCTAttachment(string: summary))
    }

    // MARK: Helpers

    /// Notes are printed with elapsed seconds and written straight to disk, so a stalled run still shows how far it got.
    private func note(_ text: String) {
        let line = String(format: "[%4.0fs] %@", Date().timeIntervalSince(started), text)
        notes.append(line); print("WALKTHROUGH: \(prefix) \(line)")
        guard let folder else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? notes.joined(separator: "\n").write(to: folder.appendingPathComponent("\(prefix)-notes.txt"), atomically: true, encoding: .utf8)
    }

    /// Screenshot plus, optionally, the accessibility tree of the current screen.
    private func snap(_ name: String, tree: Bool = false) {
        index += 1
        let label = String(format: "%@-%02d-%@", prefix, index, name)
        note("screen: \(label)")
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot); attachment.name = label; attachment.lifetime = .keepAlways; add(attachment)
        guard let folder else { return }
        try? shot.pngRepresentation.write(to: folder.appendingPathComponent(label + ".png"))
        if tree { try? app.debugDescription.write(to: folder.appendingPathComponent(label + ".txt"), atomically: true, encoding: .utf8) }
    }

    private func launch(_ name: String, fresh: Bool, extra: [String] = []) {
        prefix = name
        // `-olympus-reset` (debug builds only) starts from an empty install.
        app.launchArguments = (fresh ? ["-olympus-reset"] : []) + extra
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30), "Olympus did not reach the foreground")
        sleep(2)
    }

    /// Scroll until the element can be tapped.
    /// Scroll until the element can be tapped, in whichever direction it lies: a screen may already be scrolled
    /// past it (on a rest day the first-run test reaches Train after scrolling it to the bottom).
    private func reveal(_ element: XCUIElement) -> Bool {
        var tries = 0
        while element.exists, !element.isHittable, tries < 12 {
            if element.frame.minY < 140 { app.swipeDown() } else { app.swipeUp() }
            tries += 1
        }
        return element.exists && element.isHittable
    }

    private func button(startingWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    @discardableResult private func tap(_ label: String, timeout: TimeInterval = 4) -> Bool {
        let target = app.buttons[label].firstMatch
        guard target.waitForExistence(timeout: timeout) else { note("missing button: \(label)"); return false }
        guard reveal(target), target.isEnabled else { note("button not tappable: \(label)"); return false }
        target.tap(); return true
    }

    @discardableResult private func openTab(_ name: String) -> Bool {
        let tab = app.tabBars.buttons[name]
        guard tab.waitForExistence(timeout: 5), tab.isHittable else { note("tab not reachable: \(name)"); return false }
        tab.tap()
        // A slow simulator can take several seconds to draw the tab; wait for its title rather than a fixed second.
        if !app.navigationBars[name].waitForExistence(timeout: 30) { note("tab title not shown yet: \(name)") }
        sleep(1); return true
    }

    private func text(containing fragment: String) -> Bool {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", fragment)).firstMatch.exists
    }

    /// A fresh install opens on the welcome; "Get started" leads to the first question.
    @discardableResult private func startSetup() -> Bool {
        if app.buttons["Get started"].firstMatch.waitForExistence(timeout: 6) { passed.insert("welcome"); tap("Get started"); sleep(1) }
        return app.navigationBars["Personalize"].waitForExistence(timeout: 5)
    }

    /// Tap Continue through the remaining onboarding steps, then build without AI.
    private func finishOnboarding(save: Bool) {
        for step in 1...8 {
            let next = app.buttons["Continue"].firstMatch
            guard next.waitForExistence(timeout: 2) else { break }
            snap("onboarding-\(step)")
            guard reveal(next), next.isEnabled else { note("Continue not tappable at step \(step)"); snap("onboarding-blocked-\(step)"); break }
            next.tap(); sleep(1)
        }
        snap("onboarding-build")
        // "Build without AI" is offered only where on-device AI exists; otherwise the main button builds locally.
        if tap("Build without AI") || tap("Build my program") {
            // If the main button went to on-device AI, the app falls back by itself after a short wait; a person can also stop waiting.
            if !app.buttons["Use this program"].firstMatch.waitForExistence(timeout: 8) { note("AI build still running; stopping the wait"); tap("Stop waiting and build without AI") }
            _ = app.buttons["Use this program"].firstMatch.waitForExistence(timeout: 40)
            snap("onboarding-preview", tree: true)
        }
        if save, tap("Use this program") { sleep(2); note("program saved from onboarding"); passed.insert("onboarding") }
    }

    // MARK: Tests

    /// First-run acceptance (PREMIUM-EXPERIENCE.md): a fresh install reaches a saved plan, a logged meal and a
    /// saved workout with no account, payment or AI, and keeps them across a relaunch.
    func test1FirstRun() {
        launch("1-first-run", fresh: true)
        snap("first-launch")
        guard startSetup() else { XCTFail("onboarding was not shown on a fresh install"); return }
        XCTAssertTrue(passed.contains("welcome"), "a fresh install should open on the welcome, with one Get started button")
        note("onboarding shown on first launch")
        let goal = button(startingWith: "Aesthetic physique")
        if goal.waitForExistence(timeout: 4), reveal(goal) { goal.tap(); note("chose a primary goal") } else { note("goal option not found") }
        finishOnboarding(save: true)
        snap("after-onboarding")

        // Simplicity: what each tab is for must be on screen when it opens, before any scrolling.
        let firstThing: [String: (kind: String, label: String)] = [
            "Train": ("button", "Monday,"), "Nutrition": ("button", "Log "), "Coach": ("button", "Daily check-in")]
        for name in ["Today", "Train", "Nutrition", "Progress", "Coach"] where openTab(name) {
            snap("tab-\(name.lowercased())", tree: name == "Train" || name == "Coach")
            if let want = firstThing[name] {
                let element = button(startingWith: want.label)
                XCTAssertTrue(element.waitForExistence(timeout: 3) && element.isHittable, "\(name): '\(want.label)' should be visible without scrolling")
            }
            app.swipeUp(); snap("tab-\(name.lowercased())-scrolled")
        }

        // Log the first planned meal in one tap.
        if openTab("Nutrition") {
            // The tab may already be scrolled, so take whichever meal's toggle is on screen.
            let logButtons = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Log "))
            _ = logButtons.firstMatch.waitForExistence(timeout: 4)
            let toggles = logButtons.allElementsBoundByIndex
            if let meal = toggles.first(where: { $0.isHittable }) ?? toggles.first(where: { reveal($0) }) { meal.tap(); sleep(1); note("logged a meal"); passed.insert("meal"); snap("meal-logged") } else { note("no meal toggle found") }
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Unlog ")).firstMatch.waitForExistence(timeout: 3), "a logged meal should say so and offer to undo")
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Options for ")).firstMatch.exists, "portions and swap should stay reachable from each meal")
        }

        // Start a workout, complete two sets, finish and save.
        var savedWorkout = false
        if openTab("Today") {
            var started = tap("Start session", timeout: 2)
            if !started {
                // Today is a recovery day: start another day's workout from the weekly plan instead.
                note("no session today; starting one from Train")
                openTab("Train")
                let day = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@) AND NOT (label CONTAINS %@)", " min", "· 0 min", "Recovery")).firstMatch
                if day.waitForExistence(timeout: 4), reveal(day) {
                    note("opening: \(day.label)"); day.tap(); sleep(1); snap("day-detail")
                    started = tap("Start workout")
                } else { note("no trainable day row found on Train") }
            }
            if started {
                sleep(2); note("workout started"); snap("workout-player")
                XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Today’s aim")).firstMatch.waitForExistence(timeout: 3), "each exercise should say what to aim for today")
                for set in 1...2 {
                    guard tap("Complete set") else { break }
                    sleep(1); note("completed set \(set)"); snap("workout-set-\(set)-done")
                    let skip = app.buttons["Skip rest"].firstMatch
                    if skip.waitForExistence(timeout: 2), skip.isHittable { skip.tap(); sleep(1) }
                }
                if tap("Finish & save") {
                    sleep(1); snap("workout-finish-dialog")
                    if tap("Save completed sets") {
                        sleep(2); savedWorkout = true; note("workout saved")
                        // The summary appears once, names what was saved, and closes with one tap.
                        XCTAssertTrue(app.staticTexts["Workout saved"].waitForExistence(timeout: 4), "a summary should follow Finish & save")
                        snap("workout-summary")
                        XCTAssertTrue(tap("Done"), "the summary should close with Done")
                        sleep(1)
                    }
                }
                snap("after-workout")
            }
        }
        if openTab("Progress") { snap("progress-after-workout") }

        // Quit and relaunch: nothing logged may be lost, and onboarding must not reappear.
        app.terminate()
        launch("1-first-run", fresh: false)
        snap("relaunch")
        if app.navigationBars["Personalize"].exists || app.buttons["Get started"].exists { note("onboarding reappeared after relaunch") } else { note("no onboarding after relaunch"); passed.insert("relaunch") }
        if openTab("Progress") {
            snap("progress-after-relaunch")
            if savedWorkout, !app.staticTexts["Log your first workout to start a real progress chart."].exists { note("saved workout present after relaunch"); passed.insert("workout") } else { note("saved workout missing after relaunch") }
        }

        XCTAssertTrue(app.state == .runningForeground, "Olympus was no longer running at the end of the walkthrough")
        XCTAssertTrue(passed.contains("onboarding"), "onboarding did not produce a saved program")
        XCTAssertTrue(passed.contains("meal"), "a planned meal could not be logged")
        XCTAssertTrue(passed.contains("workout"), "a workout could not be started, saved and found after relaunch")
        XCTAssertTrue(passed.contains("relaunch"), "onboarding reappeared after relaunch")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@ OR label CONTAINS[c] %@", "subscribe", "free trial")).firstMatch.exists, "an upsell appeared during first run")
    }

    /// The same data in dark appearance with an accessibility text size, for visual review of every tab.
    func test2DarkModeLargeText() {
        XCUIDevice.shared.appearance = .dark
        launch("2-dark-large", fresh: false, extra: ["-olympus-dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        if app.navigationBars["Personalize"].exists || app.buttons["Get started"].exists { note("onboarding shown (no saved program from test1)"); tap("Close") }
        var reached = 0
        for name in ["Today", "Train", "Nutrition", "Progress", "Coach"] where openTab(name) {
            reached += 1
            snap("tab-\(name.lowercased())")
            app.swipeUp(); snap("tab-\(name.lowercased())-scrolled")
        }
        XCTAssertEqual(reached, 5, "all five tabs must stay reachable in dark mode with large text")
    }

    /// An advanced schedule: six strength and six cardio sessions with gym access. Nothing requested may be dropped.
    func test3SixStrengthSixCardio() {
        launch("3-six-six", fresh: true)
        guard startSetup() else { XCTFail("onboarding was not shown after reset"); return }
        let goal = button(startingWith: "Hybrid athlete")
        if goal.waitForExistence(timeout: 4), reveal(goal) { goal.tap() } else { note("goal option not found") }
        tap("Continue"); sleep(1)          // step 1 → 2
        snap("about-you", tree: true)
        tap("Continue"); sleep(1)          // step 2 → 3
        for (control, taps) in [("Increase Strength workouts", 4), ("Increase Gym workouts", 3), ("Increase Cardio sessions", 6)] {
            let plus = app.buttons[control].firstMatch
            guard plus.waitForExistence(timeout: 3), reveal(plus) else { note("missing control: \(control)"); XCTFail("\(control) could not be reached"); continue }
            for _ in 0..<taps where plus.isEnabled { plus.tap() }
        }
        XCTAssertTrue(tap("With lifting"), "cardio could not be placed on lifting days")
        snap("schedule", tree: true)
        tap("Continue"); sleep(1)          // step 3 → 4
        // Quick answers first: dumbbells at home, a full gym at the gym. The exact list stays one tap away.
        // "Dumbbells" in the first card (home), "Full gym" in the last (the gym).
        let dumbbells = button(startingWith: "Dumbbells")
        if dumbbells.waitForExistence(timeout: 3), reveal(dumbbells) { dumbbells.tap() } else { XCTFail("equipment answer 'Dumbbells' not reachable") }
        if let fullGym = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Full gym")).allElementsBoundByIndex.last, fullGym.exists, reveal(fullGym) { fullGym.tap() } else { XCTFail("equipment answer 'Full gym' not reachable") }
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "Choose exactly", "Chosen exactly")).firstMatch.exists, "the full equipment list should stay available")
        snap("equipment", tree: true)
        finishOnboarding(save: true)
        XCTAssertTrue(passed.contains("onboarding"), "a six-plus-six program could not be built and saved")
        if openTab("Train") {
            snap("train")
            // The saved week must hold everything that was asked for: six lifting days, cardio on six days.
            let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
            let rows = days.compactMap { day -> String? in
                let row = button(startingWith: day + ",")
                return row.waitForExistence(timeout: 2) ? row.label : nil
            }
            rows.forEach { note("week: \($0)") }
            let training = rows.filter { !$0.contains("Recovery") }
            let cardio = rows.filter { $0.localizedCaseInsensitiveContains("cardio") }
            XCTAssertEqual(rows.count, 7, "the Train tab should list all seven days")
            XCTAssertEqual(training.count, 6, "six strength sessions were requested")
            XCTAssertEqual(cardio.count, 6, "six cardio sessions were requested, sharing lifting days")
            app.swipeUp(); snap("train-week", tree: true)
            app.swipeUp(); snap("train-week-end", tree: true)
        }
    }

    /// Changing your mind: go back a step, leave onboarding without a program, and open the manual routine builder.
    func test4BackCloseAndManualRoutine() {
        launch("4-manual", fresh: true)
        guard startSetup() else { XCTFail("onboarding was not shown after reset"); return }
        let goal = button(startingWith: "General health")
        if goal.waitForExistence(timeout: 4), reveal(goal) { goal.tap() }
        tap("Continue"); sleep(1)
        XCTAssertTrue(tap("Back"), "Back must be available on step 2")
        sleep(1)
        XCTAssertTrue(text(containing: "What do you want to achieve?"), "Back did not return to the first step")
        snap("back-to-step-1")

        if tap("I already have a routine") { sleep(1); snap("manual-builder", tree: true); note("manual routine builder opened") }
        else { XCTFail("the manual routine entry was not reachable from onboarding") }

        // Leaving setup must always be possible and must leave a usable app.
        app.terminate()
        launch("4-manual", fresh: true)
        XCTAssertTrue(tap("Close"), "onboarding could not be closed")
        sleep(1)
        XCTAssertTrue(openTab("Today"), "the app was not usable after closing onboarding")
        snap("today-without-program", tree: true)
        XCTAssertTrue(app.buttons["Build my program"].firstMatch.exists, "Today should offer to build a program when none is saved")

        // A workout started by accident can be dropped while nothing is recorded in it, and leaves no trace.
        openTab("Train")
        let day = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@) AND NOT (label CONTAINS %@)", " min", "· 0 min", "Recovery")).firstMatch
        guard day.waitForExistence(timeout: 4), reveal(day) else { XCTFail("no trainable day on Train"); return }
        day.tap(); sleep(1)
        guard tap("Start workout") else { XCTFail("the workout could not be started"); return }
        sleep(2)
        XCTAssertTrue(tap("Finish & save"), "Finish & save was not reachable")
        sleep(1); snap("discard-dialog")
        XCTAssertTrue(tap("Discard workout"), "an untouched workout should offer Discard workout")
        sleep(2)
        XCTAssertFalse(app.buttons["Finish & save"].exists, "the workout screen should close after discarding")
        XCTAssertTrue(openTab("Today"), "Today was not reachable after discarding")
        XCTAssertFalse(app.buttons["Resume workout"].exists, "a discarded workout must not still be running")
        openTab("Progress")
        snap("progress-after-discard")
        note("accidental start discarded")
    }

    /// Settings live one level down from Coach, each on its own short page, and still work.
    func test5CoachMenu() {
        launch("5-coach", fresh: true)
        if app.buttons["Get started"].firstMatch.waitForExistence(timeout: 6) { tap("Close"); sleep(1) }
        XCTAssertTrue(openTab("Coach"), "Coach tab not reachable")
        snap("coach")
        func open(_ row: String) -> Bool {
            let link = button(startingWith: row)
            guard link.waitForExistence(timeout: 3), reveal(link) else { note("missing row: \(row)"); return false }
            link.tap(); sleep(1); return true
        }
        func back() { let b = app.navigationBars.buttons.firstMatch; if b.exists { b.tap(); sleep(1) } }

        XCTAssertTrue(open("Daily check-in"), "Daily check-in row missing")
        snap("check-in")
        XCTAssertTrue(tap("Save today’s check-in"), "the check-in could not be saved")
        sleep(1)
        XCTAssertTrue(app.buttons["Saved for today"].firstMatch.exists, "saving a check-in should confirm it")
        back()
        XCTAssertTrue(button(startingWith: "Daily check-in").label.contains("Saved today"), "Coach should show that today's check-in is saved")

        XCTAssertTrue(open("Nutrition targets"), "Nutrition targets row missing"); snap("nutrition-targets"); back()
        XCTAssertTrue(open("Apple Health"), "Apple Health row missing"); snap("apple-health")
        XCTAssertTrue(app.switches["Use Apple Health"].firstMatch.exists, "Apple Health should be a single switch"); back()
        XCTAssertTrue(open("Units, backup"), "backup row missing"); snap("backup")
        XCTAssertTrue(app.buttons["Export my data"].firstMatch.exists, "export must stay available"); back()
        XCTAssertTrue(open("Storage & privacy"), "storage row missing"); snap("storage", tree: true)
        XCTAssertTrue(app.buttons["Delete all my data"].firstMatch.exists, "delete must stay available"); back()
        XCTAssertTrue(open("Reminders"), "Reminders row missing"); snap("reminders")
        XCTAssertTrue(app.switches["Tell me when rest is over"].firstMatch.exists && app.switches["Remind me on training days"].firstMatch.exists, "reminders should be two plain switches, both optional"); back()
        snap("coach-end")

        // Optional body weight: add one reading and see it, with nothing asked for beforehand.
        XCTAssertTrue(openTab("Progress"), "Progress not reachable")
        XCTAssertTrue(tap("Add a reading"), "the optional body-weight log should offer to add a reading")
        let field = app.textFields["Weight in lb"].firstMatch
        if field.waitForExistence(timeout: 3) {
            field.tap(); field.typeText("165")
            XCTAssertTrue(tap("Save"), "the reading could not be saved"); sleep(1)
            XCTAssertTrue(app.staticTexts["165 lb"].firstMatch.waitForExistence(timeout: 3), "the saved reading should be shown")
            snap("body-weight")
        } else { XCTFail("the weight field did not appear") }
    }

    /// The coach: ask in plain words, see what would change, approve it, undo it. Unsafe requests are declined.
    func test6CoachChat() {
        launch("6-chat", fresh: true)
        guard startSetup() else { XCTFail("onboarding was not shown after reset"); return }
        let goal = button(startingWith: "Maximum muscle growth")
        if goal.waitForExistence(timeout: 4), reveal(goal) { goal.tap() }
        finishOnboarding(save: true)
        XCTAssertTrue(passed.contains("onboarding"), "a program is needed before chatting")
        XCTAssertTrue(openTab("Coach"), "Coach tab not reachable")
        let chat = button(startingWith: "Ask Olympus")
        XCTAssertTrue(chat.waitForExistence(timeout: 4), "chat row missing"); chat.tap(); sleep(1)
        snap("chat-empty", tree: true)

        // A question is answered from the reviewed library, with its source.
        XCTAssertTrue(tap("Will cardio affect muscle growth?"), "suggestion not tappable"); sleep(2)
        XCTAssertTrue(app.buttons["Source and limitations"].firstMatch.waitForExistence(timeout: 5), "a research answer should link its source")
        snap("chat-answer")

        // A request becomes a proposal; nothing changes until it is approved, and it can be undone.
        func send(_ text: String) -> Bool {
            let field = app.textViews["Message"].exists ? app.textViews["Message"] : app.textFields["Message"]
            guard field.waitForExistence(timeout: 4) else { note("message field not found"); return false }
            field.tap(); field.typeText(text)
            let button = app.buttons["Send"].firstMatch
            guard button.waitForExistence(timeout: 2), button.isEnabled else { note("send not enabled"); return false }
            button.tap(); sleep(2); return true
        }
        XCTAssertTrue(send("make today easier"), "a message could not be sent")
        snap("chat-proposal", tree: true)
        if app.buttons["Apply to today"].firstMatch.waitForExistence(timeout: 4) {
            XCTAssertTrue(text(containing: " set"), "the proposal should list what changes")
            XCTAssertTrue(tap("Apply to today"), "the proposal could not be applied"); sleep(1)
            XCTAssertTrue(text(containing: "Done."), "applying should be confirmed")
            let undo = button(startingWith: "Undo")
            XCTAssertTrue(undo.waitForExistence(timeout: 4) && reveal(undo), "an applied change must offer undo")
            snap("chat-applied")
            undo.tap(); sleep(1)
            XCTAssertTrue(text(containing: "Undone."), "undo should be confirmed")
            note("proposal applied and undone")
        } else {
            XCTAssertTrue(text(containing: "already a rest day"), "on a rest day the coach should say there is nothing to ease")
            note("today is a rest day; no proposal")
        }

        // Pain is never turned into a plan change.
        XCTAssertTrue(send("my knee hurts, make it shorter"), "a message could not be sent")
        XCTAssertTrue(text(containing: "qualified professional"), "a pain report should be referred to a professional")
        XCTAssertFalse(app.buttons["Apply to today"].firstMatch.exists, "a pain report must not produce a plan change")
        snap("chat-declined")
    }

    /// Apple's own accessibility audit (contrast, tap-target size, labels, Dynamic Type, clipped text, traits)
    /// on every main screen, in light and dark appearance. Findings are written to the notes for review.
    func test7AccessibilityAudit() {
        var found: [String] = []
        func audit(_ screen: String) {
            do {
                try app.performAccessibilityAudit(for: .all) { issue in
                    var what = "no element"
                    if let e = issue.element, e.exists { what = "\(e.elementType.rawValue) '\(e.label)' \(Int(e.frame.width))x\(Int(e.frame.height))" }
                    found.append("\(screen): \(issue.compactDescription) [\(what)]")
                    return true   // keep going, so one run lists everything
                }
            } catch { found.append("\(screen): audit could not run: \(error.localizedDescription)") }
        }
        launch("7-audit", fresh: true)
        if app.buttons["Get started"].firstMatch.waitForExistence(timeout: 6) { audit("Welcome") }
        guard startSetup() else { XCTFail("onboarding was not shown after reset"); return }
        audit("onboarding step 1")
        let goal = button(startingWith: "Aesthetic physique")
        if goal.waitForExistence(timeout: 4), reveal(goal) { goal.tap() }
        finishOnboarding(save: true)
        for name in ["Today", "Train", "Nutrition", "Progress", "Coach"] where openTab(name) { audit(name) }
        if openTab("Coach") {
            for row in ["Ask Olympus", "Daily check-in", "Reminders", "Apple Health", "Storage & privacy"] {
                let link = button(startingWith: row)
                if link.waitForExistence(timeout: 3), reveal(link) { link.tap(); sleep(1); audit("Coach › " + row); let back = app.navigationBars.buttons.firstMatch; if back.exists { back.tap(); sleep(1) } }
            }
        }
        if openTab("Train") {
            let day = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@)", " min", "Recovery")).firstMatch
            if day.waitForExistence(timeout: 4), reveal(day) {
                day.tap(); sleep(1); audit("Day detail")
                if tap("Start workout") { sleep(2); audit("Workout"); snap("workout") }
            }
        }
        app.terminate()
        launch("7-audit", fresh: false, extra: ["-olympus-dark"])
        for name in ["Today", "Train", "Nutrition", "Progress", "Coach"] where openTab(name) { audit("Dark · " + name) }
        found.forEach { note("AUDIT " + $0) }
        note("AUDIT total: \(found.count)")
    }

    /// "Build muscle, lose fat": the goal by its plain name, and a food starting point that is offered, never imposed.
    func test92BuildMuscleLoseFat() {
        launch("92-recomposition", fresh: true)
        guard startSetup() else { XCTFail("onboarding was not shown after reset"); return }
        let goal = button(startingWith: "Build muscle, lose fat")
        XCTAssertTrue(goal.waitForExistence(timeout: 4) && reveal(goal), "the goal should be offered by its plain name")
        goal.tap()
        finishOnboarding(save: true)
        XCTAssertTrue(passed.contains("onboarding"), "a program for this goal could not be built and saved")
        XCTAssertTrue(openTab("Train"), "Train not reachable"); snap("train")
        XCTAssertTrue(openTab("Coach"), "Coach not reachable")
        let before = button(startingWith: "Nutrition targets").label
        let row = button(startingWith: "Nutrition targets")
        XCTAssertTrue(row.waitForExistence(timeout: 3) && reveal(row), "Nutrition targets row missing"); row.tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["For building muscle and losing fat"].firstMatch.waitForExistence(timeout: 3), "this goal should offer a food starting point")
        XCTAssertTrue(tap("Work out a starting point"), "the starting point should be worked out only when asked"); sleep(1)
        // No age, height or weight was given in this run, so nothing is suggested and nothing changes.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "This needs an adult profile")).firstMatch.waitForExistence(timeout: 3), "without a full adult profile it should explain what is needed instead of guessing")
        XCTAssertFalse(app.buttons["Use these targets"].exists, "no targets should be offered without a profile")
        snap("recomposition-targets")
        let back = app.navigationBars.buttons.firstMatch; if back.exists { back.tap(); sleep(1) }
        XCTAssertEqual(button(startingWith: "Nutrition targets").label, before, "targets must not change unless the person chooses to use a suggestion")
    }

    /// Everyday movement, with sample step history (the simulator has none): the tile, the calm note, and dismissing it.
    func test91Movement() {
        launch("91-movement", fresh: true, extra: ["-olympus-steps-demo"])
        if app.buttons["Get started"].firstMatch.waitForExistence(timeout: 6) { tap("Close"); sleep(1) }
        XCTAssertTrue(openTab("Today"), "Today not reachable")
        let noteTitle = app.staticTexts["You’ve moved less than usual this week"].firstMatch
        if !noteTitle.waitForExistence(timeout: 4) { app.swipeUp() }
        XCTAssertTrue(noteTitle.waitForExistence(timeout: 3), "a clearly quieter week should be mentioned once, calmly")
        snap("movement-note")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Steps today")).firstMatch.exists, "steps should sit with the other tiles")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@ OR label CONTAINS[c] %@ OR label CONTAINS[c] %@", "wellness age", "risk", "score")).firstMatch.exists, "no score and no health claim")
        XCTAssertTrue(tap("Got it"), "the note should be easy to dismiss"); sleep(1)
        XCTAssertFalse(noteTitle.exists, "a dismissed note should go away")
        snap("movement-dismissed")
        app.terminate()
        launch("91-movement", fresh: false, extra: ["-olympus-steps-demo"])
        _ = openTab("Today")
        XCTAssertFalse(app.staticTexts["You’ve moved less than usual this week"].firstMatch.waitForExistence(timeout: 3), "it should stay dismissed after a relaunch")
    }

    /// Paste a routine you already follow, review what was read, save it, and find it on Train.
    func test9RoutineImport() {
        launch("9-import", fresh: true)
        if app.buttons["Get started"].firstMatch.waitForExistence(timeout: 6) { tap("Close"); sleep(1) }
        XCTAssertTrue(openTab("Today"), "Today not reachable")
        XCTAssertTrue(tap("Build or edit my own routine"), "the routine builder was not reachable from Today"); sleep(1)
        let paste = button(startingWith: "Paste a routine")
        XCTAssertTrue(paste.waitForExistence(timeout: 4), "paste entry missing"); paste.tap(); sleep(1)
        let editor = app.textViews.firstMatch
        guard editor.waitForExistence(timeout: 4) else { XCTFail("no text area to paste into"); return }
        editor.tap()
        editor.typeText("Monday\nBench press 3x8 @ 135 lb\nPush-ups 3x12\nWednesday\nSquat 5x5\nRun 20 min\nwarm up well\n")
        sleep(1); snap("import-read", tree: true)
        XCTAssertTrue(text(containing: "Bench press"), "the first exercise should be listed as read")
        XCTAssertTrue(text(containing: "warm up well"), "a line that was not understood should be shown")
        XCTAssertTrue(tap("Use"), "the draft could not be used"); sleep(1)
        snap("import-draft")
        // The editor is a long list; its Save button only exists once scrolled to.
        let save = app.buttons["Save my routine"].firstMatch
        var scrolls = 0
        while !save.exists, scrolls < 8 { app.swipeUp(); scrolls += 1 }
        XCTAssertTrue(tap("Save my routine"), "the imported routine could not be saved"); sleep(2)
        XCTAssertTrue(openTab("Train"), "Train not reachable")
        snap("import-train", tree: true)
        let monday = button(startingWith: "Monday,")
        XCTAssertTrue(monday.waitForExistence(timeout: 4) && monday.label.contains(" min") && !monday.label.contains("Rest day"), "Monday should be a training day after import: \(monday.exists ? monday.label : "missing")")
        let tuesday = button(startingWith: "Tuesday,")
        XCTAssertTrue(tuesday.exists && tuesday.label.contains("Rest day"), "a day that was not in the text stays a rest day")
    }

    /// A tour of the screens one level down, for visual review. Every one must be reachable in a tap or two.
    func test8InnerScreens() {
        launch("8-inner", fresh: true)
        guard startSetup() else { XCTFail("onboarding was not shown after reset"); return }
        let goal = button(startingWith: "Hybrid athlete")
        if goal.waitForExistence(timeout: 4), reveal(goal) { goal.tap() }
        finishOnboarding(save: true)
        func visit(_ tab: String, _ row: String, _ name: String, sheet: Bool = false) {
            guard openTab(tab) else { return }
            let link = button(startingWith: row)
            guard link.waitForExistence(timeout: 3), reveal(link) else { XCTFail("\(tab): '\(row)' not reachable"); return }
            link.tap(); sleep(2); snap(name); app.swipeUp(); snap(name + "-more")
            if sheet {
                let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Close", "Cancel", "Done"])).firstMatch
                if close.waitForExistence(timeout: 2) { close.tap() } else { app.swipeDown(velocity: .fast) }
            } else { let back = app.navigationBars.buttons.firstMatch; if back.exists { back.tap() } }
            sleep(1)
        }
        visit("Nutrition", "Meal planner", "meal-planner")
        visit("Nutrition", "My recipes", "recipes")
        visit("Nutrition", "Find or scan a food", "log-food")
        // A live search of the public food database. It depends on the network, so it is recorded, not asserted.
        if openTab("Nutrition") {
            let row = button(startingWith: "Find or scan a food")
            if row.waitForExistence(timeout: 3), reveal(row) {
                row.tap(); sleep(1)
                let field = app.textFields.matching(NSPredicate(format: "placeholderValue BEGINSWITH %@", "Search by name")).firstMatch
                if field.waitForExistence(timeout: 3) {
                    XCTAssertTrue(app.buttons["Choose a photo"].firstMatch.exists, "a photo of a meal should be offered beside the search")
                    field.tap(); field.typeText("greek yogurt")
                    if tap("Search") {
                        let answered = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@", "Choose one", "Nothing with usable", "The food database", "Search is unavailable")).firstMatch
                        note("food search: " + (answered.waitForExistence(timeout: 25) ? answered.label : "no answer within 25 s"))
                        snap("food-search")
                    }
                } else { XCTFail("the food search field was not found") }
                let back = app.navigationBars.buttons.firstMatch; if back.exists { back.tap(); sleep(1) }
            } else { XCTFail("Find or scan a food not reachable") }
        }
        visit("Nutrition", "Weekly grocery list", "groceries", sheet: true)
        visit("Train", "Explore workouts", "explore", sheet: true)
        visit("Train", "Change my plan", "change-plan")
        // One level further down: each way of changing the plan opens from that page.
        func viaPlan(_ row: String, _ name: String, sheet: Bool = false) {
            guard openTab("Train") else { return }
            app.swipeDown()
            let plan = button(startingWith: "Change my plan")
            guard plan.waitForExistence(timeout: 3), reveal(plan) else { XCTFail("Change my plan not reachable"); return }
            plan.tap(); sleep(1)
            let link = button(startingWith: row)
            guard link.waitForExistence(timeout: 3), reveal(link) else { XCTFail("Change my plan: '\(row)' not reachable"); return }
            link.tap(); sleep(2); snap(name); app.swipeUp(); snap(name + "-more")
            if sheet {
                let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Close", "Cancel", "Done"])).firstMatch
                if close.waitForExistence(timeout: 2) { close.tap() } else { app.swipeDown(velocity: .fast) }
                sleep(1)
            } else { let back = app.navigationBars.buttons.firstMatch; if back.exists { back.tap(); sleep(1) } }
            let back = app.navigationBars.buttons.firstMatch; if back.exists { back.tap(); sleep(1) }
        }
        viaPlan("Edit exercises and days myself", "manual-routine", sheet: true)
        viaPlan("Saved routines", "saved-routines")
        viaPlan("Gym equipment", "gym-equipment")
        visit("Train", "Sports conditioning", "sports")
        visit("Coach", "Profile & program", "profile")
        visit("Coach", "Research library", "studies")
        visit("Coach", "Reminders", "reminders")
        // The workout screen below the fold.
        if openTab("Train") {
            app.swipeDown(); app.swipeDown()   // earlier visits left the tab scrolled to its menu
            let day = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@)", " min", "Recovery")).firstMatch
            if day.waitForExistence(timeout: 4), reveal(day) {
                day.tap(); sleep(1)
                if tap("Start workout") { sleep(2); snap("workout-top"); app.swipeUp(); snap("workout-middle"); app.swipeUp(); snap("workout-end") }
            }
        }
    }
}
