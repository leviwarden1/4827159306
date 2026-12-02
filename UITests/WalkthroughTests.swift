import XCTest

/// Launches a fresh install in the simulator and walks the first-run journey, saving a screenshot and the
/// accessibility tree of each screen. This is how Olympus is looked at without a Mac or a device: the
/// screenshots are uploaded by the cloud build.
final class WalkthroughTests: XCTestCase {
    private let app = XCUIApplication()
    private var index = 0
    private var notes: [String] = []
    private var passed = Set<String>()
    private let folder = ProcessInfo.processInfo.environment["SHOT_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }

    override func setUp() { continueAfterFailure = true }

    private let started = Date()
    /// Notes are printed with elapsed seconds and written straight to disk, so a stalled run still shows how far it got.
    private func note(_ text: String) {
        let line = String(format: "[%4.0fs] %@", Date().timeIntervalSince(started), text)
        notes.append(line); print("WALKTHROUGH: \(line)")
        if let folder { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true); try? notes.joined(separator: "\n").write(to: folder.appendingPathComponent("notes.txt"), atomically: true, encoding: .utf8) }
    }

    /// Screenshot plus, optionally, the accessibility tree of the current screen.
    private func snap(_ name: String, tree: Bool = true) {
        index += 1
        let label = String(format: "%02d-%@", index, name)
        note("screen: \(label)")
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot); attachment.name = label; attachment.lifetime = .keepAlways; add(attachment)
        guard let folder else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? shot.pngRepresentation.write(to: folder.appendingPathComponent(label + ".png"))
        if tree { try? app.debugDescription.write(to: folder.appendingPathComponent(label + ".txt"), atomically: true, encoding: .utf8) }
    }

    /// Scroll until the element can be tapped.
    private func reveal(_ element: XCUIElement) -> Bool {
        var tries = 0
        while element.exists, !element.isHittable, tries < 8 { app.swipeUp(); tries += 1 }
        return element.exists && element.isHittable
    }

    @discardableResult private func tap(_ label: String, timeout: TimeInterval = 4) -> Bool {
        let button = app.buttons[label].firstMatch
        guard button.waitForExistence(timeout: timeout) else { note("missing button: \(label)"); return false }
        guard reveal(button), button.isEnabled else { note("button not tappable: \(label)"); return false }
        button.tap(); return true
    }

    func testFirstRunWalkthrough() {
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30), "Olympus did not reach the foreground")
        sleep(2)
        snap("first-launch")

        // Onboarding: no account, no payment, no AI required.
        if app.navigationBars["Personalize"].waitForExistence(timeout: 5) {
            note("onboarding shown on first launch")
            let goal = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Aesthetic physique")).firstMatch
            if goal.waitForExistence(timeout: 4), reveal(goal) { goal.tap(); note("chose a primary goal") } else { note("goal option not found") }
            for step in 1...8 {
                let next = app.buttons["Continue"].firstMatch
                guard next.waitForExistence(timeout: 2) else { break }
                snap("onboarding-step-\(step)")
                if !next.isEnabled {
                    // Steps that need a choice offer a one-tap default.
                    for prefix in ["Use suggested frequency", "Select all"] {
                        let helper = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
                        if helper.exists, reveal(helper) { helper.tap(); note("step \(step): used '\(prefix)'") }
                    }
                }
                guard reveal(next), next.isEnabled else { note("Continue not tappable at step \(step)"); snap("onboarding-blocked-\(step)"); break }
                next.tap(); sleep(1)
            }
            snap("onboarding-build")
            if tap("Build without AI") { sleep(2); snap("onboarding-preview") }
            if tap("Use this program") { sleep(2); note("program saved from onboarding"); passed.insert("onboarding") }
            let close = app.buttons["Close"].firstMatch
            if app.navigationBars["Personalize"].exists, close.exists, close.isHittable { close.tap(); sleep(1); note("onboarding closed with the Close button") }
        } else {
            note("no onboarding sheet on first launch")
        }
        snap("after-onboarding")

        // The five tabs.
        for name in ["Today", "Train", "Nutrition", "Progress", "Coach"] {
            let tab = app.tabBars.buttons[name]
            guard tab.waitForExistence(timeout: 5), tab.isHittable else { note("tab not reachable: \(name)"); continue }
            tab.tap(); sleep(1)
            snap("tab-\(name.lowercased())")
            app.swipeUp(); snap("tab-\(name.lowercased())-scrolled", tree: false)
        }

        // Log the first planned meal in one tap.
        if app.tabBars.buttons["Nutrition"].isHittable {
            app.tabBars.buttons["Nutrition"].tap(); sleep(1)
            let meal = app.buttons["Toggle meal logged"].firstMatch
            if meal.waitForExistence(timeout: 4), reveal(meal) { meal.tap(); sleep(1); note("logged a meal"); passed.insert("meal"); snap("meal-logged") } else { note("no meal toggle found") }
        }

        // Start today's workout, complete two sets, finish and save.
        var savedWorkout = false
        if app.tabBars.buttons["Today"].isHittable {
            app.tabBars.buttons["Today"].tap(); sleep(1)
            var started = tap("Start session", timeout: 2)
            if !started {
                // Today is a recovery day: start another day's workout from the weekly plan instead.
                note("no session today; starting one from Train")
                app.tabBars.buttons["Train"].tap(); sleep(1)
                let day = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT (label CONTAINS %@) AND NOT (label CONTAINS %@)", " min", "· 0 min", "Recovery")).firstMatch
                if day.waitForExistence(timeout: 4), reveal(day) {
                    note("opening: \(day.label)"); day.tap(); sleep(1); snap("day-detail")
                    started = tap("Start workout")
                } else { note("no trainable day row found on Train") }
            }
            if started {
                sleep(2); note("workout started"); snap("workout-player")
                for set in 1...2 {
                    guard tap("Complete set") else { break }
                    sleep(1); note("completed set \(set)"); snap("workout-set-\(set)-done", tree: set == 1)
                    let skip = app.buttons["Skip rest"].firstMatch
                    if skip.waitForExistence(timeout: 2), skip.isHittable { skip.tap(); sleep(1) }
                }
                if tap("Finish & save") {
                    sleep(1); snap("workout-finish-dialog")
                    if tap("Save completed sets") { sleep(2); savedWorkout = true; note("workout saved") }
                }
                snap("after-workout")
            }
        }
        if app.tabBars.buttons["Progress"].isHittable { app.tabBars.buttons["Progress"].tap(); sleep(1); snap("progress-after-workout") }

        // Quit and relaunch: nothing logged may be lost, and onboarding must not reappear.
        app.terminate(); app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30), "Olympus did not relaunch")
        sleep(2)
        snap("relaunch")
        if app.navigationBars["Personalize"].exists { note("onboarding reappeared after relaunch") } else { note("no onboarding after relaunch"); passed.insert("relaunch") }
        if app.tabBars.buttons["Progress"].waitForExistence(timeout: 5), app.tabBars.buttons["Progress"].isHittable {
            app.tabBars.buttons["Progress"].tap(); sleep(1); snap("progress-after-relaunch")
            if savedWorkout, !app.staticTexts["Log your first workout to start a real progress chart."].exists { note("saved workout present after relaunch"); passed.insert("workout") } else { note("saved workout missing after relaunch") }
        }

        let summary = notes.joined(separator: "\n")
        add(XCTAttachment(string: summary))
        if let folder { try? summary.write(to: folder.appendingPathComponent("notes.txt"), atomically: true, encoding: .utf8) }
        XCTAssertTrue(app.state == .runningForeground, "Olympus was no longer running at the end of the walkthrough")
        // First-run acceptance (PREMIUM-EXPERIENCE.md): a fresh install reaches a saved plan, a logged meal and a
        // saved workout with no account, payment or AI, and keeps them across a relaunch.
        XCTAssertTrue(passed.contains("onboarding"), "onboarding did not produce a saved program")
        XCTAssertTrue(passed.contains("meal"), "a planned meal could not be logged")
        XCTAssertTrue(passed.contains("workout"), "a workout could not be started, saved and found after relaunch")
        XCTAssertTrue(passed.contains("relaunch"), "onboarding reappeared after relaunch")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@ OR label CONTAINS[c] %@", "subscribe", "free trial")).firstMatch.exists, "an upsell appeared during first run")
    }
}
