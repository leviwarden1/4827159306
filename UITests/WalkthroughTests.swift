import XCTest

/// Launches a fresh install in the simulator and walks the first-run journey, saving a screenshot and the
/// accessibility tree of each screen. This is how Olympus is looked at without a Mac or a device: the
/// screenshots are uploaded by the cloud build.
final class WalkthroughTests: XCTestCase {
    private let app = XCUIApplication()
    private var index = 0
    private var notes: [String] = []
    private let folder = ProcessInfo.processInfo.environment["SHOT_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }

    override func setUp() { continueAfterFailure = true }

    private func note(_ text: String) { notes.append(text); print("WALKTHROUGH: \(text)") }

    /// Screenshot plus, optionally, the accessibility tree of the current screen.
    private func snap(_ name: String, tree: Bool = true) {
        index += 1
        let label = String(format: "%02d-%@", index, name)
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
            for step in 1...8 {
                let next = app.buttons["Continue"].firstMatch
                guard next.exists else { break }
                snap("onboarding-step-\(step)")
                guard reveal(next), next.isEnabled else { note("Continue not tappable at step \(step)"); break }
                next.tap(); sleep(1)
            }
            snap("onboarding-build")
            if tap("Build without AI") { sleep(2); snap("onboarding-preview") }
            if tap("Use this program") { sleep(2); note("program saved from onboarding") }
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
            if meal.waitForExistence(timeout: 4), reveal(meal) { meal.tap(); sleep(1); note("logged a meal"); snap("meal-logged") } else { note("no meal toggle found") }
        }

        // Start today's workout from Today.
        if app.tabBars.buttons["Today"].isHittable {
            app.tabBars.buttons["Today"].tap(); sleep(1)
            if tap("Start session") { sleep(2); note("workout started"); snap("workout-player"); app.swipeUp(); snap("workout-player-scrolled", tree: false) }
        }

        let summary = notes.joined(separator: "\n")
        add(XCTAttachment(string: summary))
        if let folder { try? summary.write(to: folder.appendingPathComponent("notes.txt"), atomically: true, encoding: .utf8) }
        XCTAssertTrue(app.state == .runningForeground, "Olympus was no longer running at the end of the walkthrough")
    }
}
