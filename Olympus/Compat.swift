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
}
