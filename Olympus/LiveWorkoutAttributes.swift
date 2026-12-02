import ActivityKit
import Foundation
struct LiveWorkoutAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var exercise: String; var completed: Int; var total: Int; var restUntil: Date?
    }
    var workout: String; var began: Date
}
