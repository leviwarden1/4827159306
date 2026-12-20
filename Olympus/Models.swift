import Foundation

struct Exercise: Identifiable, Codable, Hashable {
    var id: String { name }
    let name: String; let muscle: String; let sets: Int; let low: Int; let high: Int
    let weight: Double; let increment: Double; let unit: String; let rest: Int; let cues: [String]
    /// Stable identity for a person's own exercise, so renaming it keeps its history. Nil for library exercises,
    /// which are identified by their name.
    var uid: String? = nil
    /// The key history is filed under. Unlike `id` (the name, unique within one workout) it ignores
    /// capitalisation and spacing, and follows `uid` across a rename.
    var key: String { uid ?? Exercise.nameKey(name) }
    static func nameKey(_ name: String) -> String { name.lowercased().split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }).joined(separator: " ") }
    var target: String { "\(sets) × \(low)–\(high) \(unit == "seconds" ? "sec" : "reps")" }
}
struct DayPlan: Identifiable, Codable, Hashable {
    var id: Int { weekday }; let weekday: Int; let name: String; let location: String; let symbol: String; let minutes: Int; let exercises: [Exercise]; let cardio: Int; let note: String
}
struct LiftSet: Identifiable, Codable, Hashable {
    var id = UUID(); var weight: Double; var reps: Int; var done = false; var reserve = 3
}
struct ExerciseLog: Identifiable, Codable, Hashable {
    var id = UUID(); let exercise: String; let date: Date; let sets: [LiftSet]; var excludeFromProgression:Bool? = nil
    /// Load convention the sets were recorded in (for example "lbs / hand"). Nil in logs saved before 2.1.
    var unit: String? = nil
    /// History key of the exercise when it was logged (`Exercise.key`). Nil in logs saved before 2.2, which are filed by name.
    var key: String? = nil
    var historyKey: String { key ?? Exercise.nameKey(exercise) }
}
struct SessionLog: Identifiable, Codable, Hashable {
    var id = UUID(); let day: Int; let date: Date; let duration: Int; let completed: Int; let total: Int; let cardio: Int; var name: String? = nil; var activeCalories: Double? = nil; var activity: WorkoutKind? = nil; var adHoc: Bool? = nil
}
struct ActiveSession: Codable {
    let day: Int; let date: Date; var sets: [String:[LiftSet]]; var cardio = 0; var snapshot: DayPlan? = nil; var activity: WorkoutKind? = nil; var adHoc: Bool? = nil; var restUntil: Date? = nil
    /// Last time a set was changed. Lets an abandoned session be closed without counting idle hours as training.
    var lastActivity: Date? = nil
}
struct Meal: Identifiable, Codable, Hashable {
    var id: String { customID ?? name }; let name: String; let slot: String; let calories: Int; let protein: Int; let ingredients: [String]; let method: String; var customID: String? = nil; var nutrition:RecipeNutrients? = nil
}
/// One optional body-weight reading, stored in pounds whatever unit it was entered in.
struct WeightEntry: Identifiable, Codable, Hashable { var id = UUID(); let date: Date; let pounds: Double }
/// Notification choices. Everything is off until the person turns it on.
struct ReminderSettings: Codable, Equatable { var restAlerts = false; var workoutReminders = false; var hour = 17; var minute = 30 }
struct CheckIn: Codable { var sleep = 8.0; var energy = 3; var soreness = 2 }
struct Profile: Codable { var calories = 2600; var protein = 120; var audio = true; var health = false; var beginner = true; var checkIn = CheckIn() }
struct AppData: Codable {
    var logs: [ExerciseLog] = []; var sessions: [SessionLog] = []; var active: ActiveSession?; var meals: [String:Set<String>] = [:]; var grocery: Set<String> = []; var profile = Profile(); var swaps: [String:Int] = [:]; var trainingPreferences: TrainingPreferences?; var customPlan: PlanResult?; var supplementChecks: [String:Set<String>]?; var fitnessProfile: FitnessProfile?; var startingLoads: [String:Double]?; var savedRoutines:[SavedRoutine]?; var mealPortions:[String:[String:Double]]?; var extraFoods:[String:[ExtraFood]]?; var dayOverrides:[String:DayPlan]?; var unitKG:Bool?; var gymInventories:[GymInventory]?; var selectedGym:UUID?; var foodPreferences:FoodPreferences?; var mealPlans:[String:[String]]?; var savedFoods:[ExtraFood]?; var personalRecipes:[PersonalRecipe]?; var recipeSelections:[String:[String:Meal]]?; var checkInDate:Date?; var rememberCoach:Bool?; var coachMessages:[LocalCoachMessage]?
    /// Meals exactly as they were when logged, by day key then meal id. History never depends on the current catalog, plan or preferences.
    var mealSnapshots:[String:[String:Meal]]?
    /// Optional body-weight log (2.4). Nil until the person adds a reading.
    var bodyWeights:[WeightEntry]?
    /// Notification choices (2.4). Nil means everything is off.
    var reminders:ReminderSettings?
    /// When the "moved less than usual" note was last dismissed (2.5). Step counts themselves are never stored.
    var movementNoteDismissed:Date?
}
enum Progression {
    static func next(exercise: Exercise, previous: [LiftSet]?) -> Double {
        guard let previous, !previous.isEmpty else { return exercise.weight }
        let done = previous.filter(\.done)
        guard let last = done.last else { return exercise.weight }
        guard exercise.unit != "seconds", exercise.increment > 0 else { return last.weight }
        let matched = done.allSatisfy { abs($0.weight - last.weight) < 0.001 }
        return done.count == previous.count && matched && done.allSatisfy { $0.reps >= exercise.high && $0.reserve >= 1 } ? last.weight + exercise.increment : last.weight
    }
}

struct FitnessProfile: Codable, Equatable {
    var age: Int? = nil; var heightInches: Double? = nil; var weightPounds: Double? = nil
    var experience: Experience = .beginner
    var sex: TrainingSex? = nil
    enum TrainingSex: String, Codable, CaseIterable {case male="Male", female="Female", other="Other / not listed", undisclosed="Prefer not to say"}
    enum Experience: String, Codable, CaseIterable { case beginner = "Beginner", intermediate = "Intermediate", experienced = "Experienced" }
    var valid: Bool { (age.map{(13...110).contains($0)} ?? true) && (heightInches.map{$0.isFinite && (36...96).contains($0)} ?? true) && (weightPounds.map{$0.isFinite && (45...800).contains($0)} ?? true) }
    // Conservative trial loads, never a predicted strength or body-type classification.
    func trial(_ e:Exercise) -> Double {
        guard valid, e.weight>0, e.increment>0, e.unit != "bodyweight" else{return e.weight}
        let scale = (experience == .beginner ? 0.75 : 1.0) * ((weightPounds ?? 140)<110 ? 0.75:1.0) * ((age ?? 25)<18 || (age ?? 25)>=70 ? 0.75:1.0)
        let step=min(e.increment,e.weight);return min(e.weight,max(step,(e.weight*scale/step).rounded(.down)*step))
    }
}
enum LoadChoice: String, CaseIterable {case suggested="Use suggestion", smaller="Smaller increase", hold="Keep previous", reduce="Reduce load", custom="Custom load"}
extension Progression {
    static func choice(_ choice:LoadChoice, exercise:Exercise, previous:Double?, suggested:Double, custom:Double=0) -> Double {
        let base=previous ?? suggested
        switch choice {case .suggested:return suggested;case .smaller:return base+max(0,suggested-base)/2;case .hold:return base;case .reduce:return max(0,base-exercise.increment);case .custom:return custom.isFinite ? max(0,custom):base}
    }
}
enum WorkoutKind: String, Codable, CaseIterable, Identifiable {
    case strength="Strength training", mixed="Mixed training", running="Running", walking="Walking", cycling="Cycling", swimming="Swimming", rowing="Rowing", hiking="Hiking", elliptical="Elliptical", stairs="Stair climbing", yoga="Yoga", pilates="Pilates", dance="Dance", mobility="Mobility", intervals="Intervals", sport="Sport practice", other="Other activity"
    var id:String {rawValue}
    var aerobic:Bool {switch self {case .running,.walking,.cycling,.swimming,.rowing,.hiking,.elliptical,.stairs,.dance,.intervals:return true;default:return false}}
    var timed:Bool {self != .strength && self != .mixed}
}
