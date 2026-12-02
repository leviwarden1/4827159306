import SwiftUI

// Small conveniences the views rely on that SwiftUI does not provide itself.

extension NavigationLink where Label == SwiftUI.Label<Text, Image> {
    /// A navigation link with a titled SF Symbol label, matching `Button(_:systemImage:action:)`.
    init(_ title: String, systemImage: String, @ViewBuilder destination: () -> Destination) {
        self.init(destination: destination) { SwiftUI.Label(title, systemImage: systemImage) }
    }
}
