import SwiftUI

// Small conveniences the views rely on that SwiftUI does not provide itself.

extension NavigationLink where Label == SwiftUI.Label<Text, Image> {
    /// A navigation link with a titled SF Symbol label, matching `Button(_:systemImage:action:)`.
    init(_ title: String, systemImage: String, @ViewBuilder destination: () -> Destination) {
        self.init(destination: destination) { SwiftUI.Label(title, systemImage: systemImage) }
    }
}

/// Summary tiles: two columns normally, one at accessibility text sizes, where two columns
/// break a value such as "30 / 120 g" across lines.
struct MetricGrid<Content: View>: View {
    @Environment(\.dynamicTypeSize) var size
    var spacing: CGFloat? = nil
    @ViewBuilder var content: Content
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: size.isAccessibilitySize ? 1 : 2), spacing: spacing) { content }
    }
}

/// Launch arguments used only by the simulator tests. Compiled out of release builds.
enum DebugOptions {
    static var colorScheme: ColorScheme? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-olympus-dark") { return .dark }
        #endif
        return nil
    }
    /// Sample step history for simulator screenshots: a usual month, then a quieter week. Compiled out of release builds.
    static var demoSteps: [StepDay]? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-olympus-steps-demo") {
            let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
            return (0...35).compactMap { age in calendar.date(byAdding: .day, value: -age, to: today).map { StepDay(day: $0, steps: age == 0 ? 1512 : age <= 7 ? 4700 + age * 60 : 7600 + (age % 5) * 180) } }
        }
        #endif
        return nil
    }
}

/// A light tap for the three moments that matter: a set completed, a meal logged, a workout saved.
/// Kept out of `Root` so that view's body stays small enough for the compiler.
struct LoggingHaptics: ViewModifier {
    @EnvironmentObject var store: Store
    private var setsDone: Int { store.data.active?.sets.values.joined().filter(\.done).count ?? 0 }
    private var mealsLogged: Int { store.data.meals.values.reduce(0) { $0 + $1.count } }
    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.impact(weight: .medium), trigger: setsDone) { old, new in new > old }
            .sensoryFeedback(.selection, trigger: mealsLogged) { old, new in new > old }
            .sensoryFeedback(.success, trigger: store.data.sessions.count) { old, new in new > old }
    }
}
