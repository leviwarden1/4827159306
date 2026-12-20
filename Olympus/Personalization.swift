import Foundation

enum FitnessGoal: String, Codable, CaseIterable, Identifiable {
    case muscle = "Build muscle", strength = "Build strength", endurance = "Improve endurance", general = "General fitness", core = "Core development"
    var id: String { rawValue }
}
enum PrimaryGoal: String, Codable, CaseIterable, Identifiable {
    case aesthetic = "Aesthetic physique", muscle = "Maximum muscle growth", strength = "Strength & power", hybrid = "Hybrid athlete", endurance = "Endurance & conditioning", general = "General health & fitness", recomposition = "Body recomposition"
    var id:String { rawValue }
    /// The name shown to people. The stored value keeps its original wording so saved programs still load.
    var title:String { self == .recomposition ? "Build muscle, lose fat" : rawValue }
    var symbol:String { switch self { case .aesthetic: "figure.strengthtraining.traditional"; case .muscle: "dumbbell.fill"; case .strength: "bolt.fill"; case .hybrid: "figure.run"; case .endurance: "heart.fill"; case .general: "figure.mind.and.body"; case .recomposition: "arrow.triangle.2.circlepath" } }
    var detail:String { switch self {
        case .aesthetic: "A balanced, athletic look with a strong core. You choose which muscles get extra attention."
        case .muscle: "Build as much muscle as you can, with weights that go up gradually."
        case .strength: "Get stronger at the main lifts, with heavier sets and longer rests."
        case .hybrid: "Build muscle and stamina together."
        case .endurance: "Go further and faster, with better stamina and heart fitness."
        case .general: "Feel stronger, move well and look after your heart."
        case .recomposition: "Lift to build muscle while losing fat slowly. You approve any food target yourself."
    } }
    var baseGoals:Set<FitnessGoal> { switch self {
        case .aesthetic: [.muscle,.core]; case .muscle: [.muscle]; case .strength: [.strength]; case .hybrid: [.muscle,.endurance,.strength]; case .endurance: [.endurance]; case .general: [.general,.endurance]; case .recomposition: [.muscle,.general]
    } }
    var suggestedLifts:Int { switch self {case .aesthetic,.muscle,.strength,.hybrid:4;case .endurance:2;case .general,.recomposition:3} }
    var suggestedCardio:Int { switch self {case .endurance:4;case .strength:1;default:2} }
}
enum Equipment: String, Codable, CaseIterable, Identifiable {
    case dumbbells = "Dumbbells", bench = "Bench", inclineBench = "Adjustable incline bench", cables = "Cable station", pulldown = "Lat pulldown machine", smith = "Smith machine", chestPress = "Chest press machine", pecDeck = "Reverse pec deck", legPress = "Leg press", legCurl = "Leg curl machine", legExtension = "Leg extension machine", pullup = "Pull-up bar", bands = "Resistance bands", bike = "Stationary bike", treadmill = "Treadmill", sliders = "Exercise sliders"
    var id: String { rawValue }
}
enum TrainingDay: String, Codable, CaseIterable, Identifiable {
    case home = "Home lift", gym = "Gym lift", cardio = "Cardio", rest = "Rest"
    var id: String { rawValue }
}
enum CardioPlacement: String, Codable, CaseIterable, Identifiable {
    case automatic = "Let AI decide", together = "With lifting", separate = "Separate days when possible", manual = "Choose exact days"
    var id: String { rawValue }
}
enum Sport: String, Codable, CaseIterable, Identifiable {
    case archery = "Archery", running = "Running / track", cycling = "Cycling", swimming = "Swimming", basketball = "Basketball", soccer = "Soccer", football = "Football", baseball = "Baseball / softball", tennis = "Tennis / racket sports", volleyball = "Volleyball", wrestling = "Wrestling / combat sports", golf = "Golf", hiking = "Hiking", other = "Other sport"
    var id:String {rawValue}
    var focus:[String] {switch self {
    case .archery: ["row","rear delts","core","grip"]
    case .running,.cycling,.hiking,.soccer: ["hinge","glutes","calves","core"]
    case .basketball,.volleyball,.football,.tennis: ["quads","glutes","calves","core"]
    case .swimming,.baseball: ["row","rear delts","core"]
    case .wrestling: ["row","hinge","grip","core"]
    case .golf: ["glutes","row","core"]
    case .other: ["core"]
    }}
    var conditioning:String {switch self {
    case .archery: "Upper-back endurance, shoulder control, grip and trunk stability; avoid exhausting the drawing shoulder before practice."
    case .running,.cycling,.hiking: "Aerobic base, lower-body strength and gradual sport-specific endurance."
    case .swimming: "Aerobic base, upper-back strength and shoulder control. Use pool practice for swimming technique."
    case .basketball,.soccer,.football,.tennis,.volleyball: "Lower-body strength, trunk stability and an aerobic base. Introduce speed, agility and jumping gradually with a coach."
    case .baseball: "Trunk stability and shoulder control; coordinate throwing load with your sport coach."
    case .wrestling: "Whole-body strength, grip and aerobic conditioning; manage hard practice fatigue."
    case .golf: "Hip strength, balance and trunk control. Practice rotational skill separately."
    case .other: "General strength, aerobic fitness and mobility; coordinate sport-specific drills with a coach."
    }}
}
enum TrackEvent: String, Codable, CaseIterable, Identifiable {
    case sixty="60 m", hundred="100 m", twoHundred="200 m", sprintLong="400 m", eightHundred="800 m", middle="1500 / 1600 m / mile", distance="3000 m+ / cross country", shortHurdles="100 / 110 m hurdles", longHurdles="300 / 400 m hurdles", steeple="Steeplechase", longJump="Long jump", tripleJump="Triple jump", highJump="High jump", poleVault="Pole vault", shot="Shot put", discus="Discus", javelin="Javelin", hammer="Hammer / weight throw", relays="Relays", combined="Combined events"
    var id:String {rawValue}
    var focus:[String] {switch self {
        case .sixty,.hundred,.twoHundred,.sprintLong,.relays: ["hinge","glutes","calves","quads","core"]
        case .eightHundred,.middle,.distance,.steeple: ["calves","quads","hinge","glutes","core"]
        case .shortHurdles,.longHurdles: ["glutes","hinge","core","calves","quads"]
        case .longJump,.tripleJump,.highJump: ["glutes","calves","quads","hinge","core"]
        case .poleVault: ["vertical pull","row","core","glutes","hinge","grip"]
        case .shot,.discus,.hammer: ["chest","row","shoulder press","hinge","core","grip","quads"]
        case .javelin: ["row","rear delts","core","hinge","glutes","grip"]
        case .combined: ["quads","hinge","row","core","calves"]
    }}
    var detail:String {switch self {
        case .sixty,.hundred,.twoHundred: "Acceleration and maximum speed practice with coach; posterior-chain strength."
        case .sprintLong: "Speed endurance and sprint mechanics with coach; manage hard running and lower-body strength fatigue."
        case .eightHundred,.middle: "Balance aerobic capacity and event pace practice; coordinate hard sessions with coach."
        case .distance,.steeple: "Aerobic base, running economy, calf and hip strength; coordinate mileage and quality sessions."
        case .shortHurdles,.longHurdles: "Sprint mechanics, hip mobility and hurdle technique with coach."
        case .longJump,.tripleJump,.highJump: "Approach, takeoff and landing skills with coach; lower-body strength and trunk control."
        case .poleVault: "Coached vault technique and approach; pulling strength, grip, trunk control and leg strength."
        case .shot,.discus,.hammer: "Whole-body strength and rotational/throwing technique with coach; manage shoulder load."
        case .javelin: "Approach and throwing skill with coach; shoulder control, trunk stability and whole-body strength."
        case .relays: "Coached sprint or distance training and exchange technique; match conditioning to relay distance."
        case .combined: "Balance event practice, whole-body strength and recovery."
    }}
}
enum MuscleFocus: String, Codable, CaseIterable, Identifiable {
    case abs="Abs & core", chest="Chest", shoulders="Shoulders / delts", back="Back / lats", arms="Arms", legs="Legs", glutes="Glutes", calves="Calves", hamstrings="Hamstrings", quads="Quadriceps", biceps="Biceps", triceps="Triceps", grip="Forearms / grip"
    var id:String {rawValue}
    var groups:[String] {switch self {case .abs:["abs","core"];case .chest:["chest"];case .shoulders:["side delts","rear delts","shoulder press"];case .back:["vertical pull","row"];case .arms:["biceps","triceps","grip"];case .legs:["quads","hinge","glutes","hamstrings","calves","quad isolation"];case .glutes:["glutes","hinge"];case .calves:["calves"];case .hamstrings:["hamstrings","hinge"];case .quads:["quads","quad isolation"];case .biceps:["biceps"];case .triceps:["triceps"];case .grip:["grip"]}}
}
struct SportPractice: Codable, Equatable, Identifiable {
    var sport:Sport; var days:Set<Int> = []; var minutes:Int = 60; var demanding:Bool = true
    var trackEvents:Set<TrackEvent>? = nil
    var eventFocus:[String] {let events=trackEvents ?? [];return sport == .running && !events.isEmpty ? events.sorted{$0.rawValue<$1.rawValue}.flatMap(\.focus):sport.focus}
    var conditioning:String {let events=trackEvents ?? [];return sport == .running && !events.isEmpty ? events.sorted{$0.rawValue<$1.rawValue}.map{"\($0.rawValue): \($0.detail)"}.joined(separator:" "):sport.conditioning}
    var id:Sport {sport}
}
struct TrainingPreferences: Codable, Equatable {
    var sports: [SportPractice]? = nil
    var focusMuscles:Set<MuscleFocus>? = nil
    var fitnessProfile:FitnessProfile? = nil
    var focusContext:String {(focusMuscles ?? []).map(\.rawValue).sorted().joined(separator:", ")}
    var sportNotes: String? = nil
    var selectedSports:[SportPractice] {sports ?? []}
    var sportContext:String {selectedSports.map { "\($0.sport.rawValue): days \($0.days.sorted()), \($0.minutes) min, demanding: \($0.demanding), events: \(($0.trackEvents ?? []).map(\.rawValue).sorted().joined(separator:", ")), focus: \($0.conditioning)" }.joined(separator:"; ") + " " + (sportNotes ?? "")}
    func demandingPractice(_ day:Int) -> Bool {selectedSports.contains{$0.demanding && $0.days.contains(day)}}
    var mixedCardioDays: Set<Int>? = nil
    var cardioPlacement: CardioPlacement? = nil
    var cardioWeekdays: Set<Int> { Set(CustomPlanner.weekdays.filter { schedule[$0] == .cardio || ((schedule[$0] == .home || schedule[$0] == .gym) && (mixedCardioDays?.contains($0) ?? false)) }) }
    var liftingWeekdays: [Int] { CustomPlanner.weekdays.filter { schedule[$0] == .home || schedule[$0] == .gym } }

    // Optional fields preserve compatibility with saved v1.1 profiles.
    var primaryGoal: PrimaryGoal? = nil
    var goalDescription: String? = nil
    var effectiveGoals: Set<FitnessGoal> { (primaryGoal?.baseGoals ?? []).union(goals) }
    var goalTitle:String { primaryGoal?.title ?? "Personalized fitness" }
    var goals: Set<FitnessGoal> = [.muscle, .endurance, .core]
    var schedule: [Int:TrainingDay] = [2:.gym,3:.home,4:.cardio,5:.gym,6:.home,7:.cardio,1:.rest]
    var home: Set<Equipment> = [.dumbbells,.bench,.legPress,.bike]
    var gym: Set<Equipment> = Set(Equipment.allCases)
    var minutes = 60
    var beginner = true
    var adultConfirmed = false
    var supplements = false
    var healthConcerns = true
    var stimulantSensitive = true
    var dietaryProteinGap = false
    var longSweatySessions = false
    var avoid: Set<String> = []
}
struct Candidate: Hashable {
    let exercise: Exercise
    let required: Set<Equipment>
    init(_ exercise:Exercise,_ required:Set<Equipment> = []) { self.exercise=exercise; self.required=required }
}
struct PlanSlot {
    let day:Int; let group:String; let candidates:[Candidate]
    var key:String { "\(day):\(group)" }
}
struct PlanResult: Codable {
    var days:[DayPlan]; var warnings:[String]; var origin:String
    var resolvedSchedule:[Int:TrainingDay]? = nil
    var resolvedMixedCardioDays:Set<Int>? = nil
    var manual:Bool? = nil
}
enum CustomPlanner {
    static let weekdays = [2,3,4,5,6,7,1]
    /// Six active days at most; Gym visits are a subset of lifting days.
    static func suggestedSchedule(lifts:Int, cardio:Int, gym:Int) -> [Int:TrainingDay] {
        let l=max(0,min(6,lifts)), c=max(0,min(6-l,cardio)), g=max(0,min(l,gym))
        let arrangements:[Int:[Int]]=[0:[],1:[2],2:[2,5],3:[2,4,6],4:[2,3,5,6],5:[2,3,4,6,7],6:[2,3,4,5,6,7]]
        let liftDays=arrangements[l] ?? []
        // Prefer gym for upper-body sessions where cable / pulling equipment helps.
        let orderedGym=liftDays.enumerated().filter{$0.offset%2==0}.map{$0.element} + liftDays.enumerated().filter{$0.offset%2==1}.map{$0.element}
        let gymDays=Set(orderedGym.prefix(g))
        var schedule=Dictionary(uniqueKeysWithValues:weekdays.map{($0,TrainingDay.rest)})
        for d in liftDays {schedule[d]=gymDays.contains(d) ? .gym:.home}
        let available=[4,7,3,5,6,2].filter{!liftDays.contains($0)}
        for d in available.prefix(c) {schedule[d] = .cardio}
        return schedule
    }
    // Cardio frequency is independent of lifting frequency. Keep one recovery day in generated schedules.
    static func arranged(_ p:TrainingPreferences, cardio:Int, placement:CardioPlacement, variant:Int = 0) -> TrainingPreferences {
        var next=p
        let lifts=p.liftingWeekdays
        let c=max(0,min(6,cardio))
        let free=[4,7,3,5,6,2,1].filter{!lifts.contains($0)}
        let freeBudget=max(0,6-lifts.count)
        let separate=Array(free.prefix(freeBudget))
        let upper=lifts.enumerated().filter{$0.offset % 2 == 0}.map{$0.element}
        let lower=lifts.filter{!upper.contains($0)}
        let preferred = variant == 2 ? Array((upper+lower).reversed()) : upper+lower
        let useTogether = placement == .together || (placement == .automatic && variant != 1 && p.primaryGoal != .endurance)
        let order = useTogether ? preferred+separate : separate+preferred
        let prioritized=order.filter{!p.demandingPractice($0)} + order.filter{p.demandingPractice($0)}
        let chosen=Set(prioritized.prefix(c))
        for d in weekdays where !lifts.contains(d) { next.schedule[d]=chosen.contains(d) ? .cardio : .rest }
        next.mixedCardioDays=Set(lifts.filter{chosen.contains($0)})
        return next
    }
    static func frequency(_ p:TrainingPreferences,lifts:Int,cardio:Int,gym:Int,placement:CardioPlacement) -> TrainingPreferences {
        var next=p
        next.schedule=suggestedSchedule(lifts:lifts,cardio:0,gym:gym)
        next.cardioPlacement=placement == .manual ? .automatic : placement
        return arranged(next,cardio:cardio,placement:next.cardioPlacement ?? .automatic)
    }
    static func schedulingOptions(_ p:TrainingPreferences) -> [TrainingPreferences] {
        guard (p.cardioPlacement ?? .automatic) == .automatic else { return [p] }
        let c=p.cardioWeekdays.count
        guard c>0 else {return [p]}
        let options=[p,arranged(p,cardio:c,placement:.together),arranged(p,cardio:c,placement:.separate),arranged(p,cardio:c,placement:.together,variant:2)]
        var unique:[TrainingPreferences]=[]
        for option in options where !unique.contains(where:{$0.schedule == option.schedule && $0.cardioWeekdays == option.cardioWeekdays}) {unique.append(option)}
        return unique
    }
    static func cardioMinutes(_ p:TrainingPreferences, day:Int) -> Int {
        guard p.cardioWeekdays.contains(day) else {return 0}
        if p.liftingWeekdays.contains(day) { return min(p.minutes/3,p.beginner ? 15 : 20) }
        return min(p.minutes,p.primaryGoal == .endurance ? (p.beginner ? 30:50) : (p.beginner ? 25:40))
    }
    static func ex(_ name:String,_ muscle:String,_ low:Int,_ high:Int,_ weight:Double,_ inc:Double,_ unit:String,_ cues:[String],_ rest:Int=90) -> Exercise { Plan.e(name,muscle,2,low,high,weight,inc,unit,rest,cues) }
    static let dbPress = ex("Dumbbell floor press","Chest",8,12,10,2.5,"lbs / hand",["Lie on floor with knees bent.","Lower upper arms gently to floor, then press.","Keep wrists stacked and avoid bouncing."],120)
    static let pushup = ex("Push-up","Chest",6,15,0,0,"bodyweight",["Use a wall or stable raised surface if needed.","Keep body aligned and elbows comfortably angled.","Lower under control and press away."],120)
    static let dbLateral = ex("Dumbbell lateral raise","Side delts",12,20,5,2.5,"lbs / hand",["Keep elbows soft.","Raise arms outward without swinging.","Lower slowly within a comfortable range."])
    static let dbRow = ex("Supported one-arm dumbbell row","Upper back",8,12,10,2.5,"lbs / hand",["Support free hand on thigh or stable surface.","Hinge at hips with neutral back.","Draw elbow back without twisting."],120)
    static let bandRow = ex("Seated resistance-band row","Upper back",10,20,0,0,"bodyweight",["Sit tall with band securely looped around feet; inspect band first.","Pull elbows back without leaning.","Return slowly; stop if the band slips."])
    static let pullup = ex("Pull-up","Lats",3,10,0,0,"bodyweight",["Use a secure rated bar.","Pull without swinging; use controlled assistance if needed.","Lower gently; stop if painful."],150)
    static let squat = ex("Bodyweight squat","Quadriceps",8,20,0,0,"bodyweight",["Stand with comfortable foot spacing.","Sit down with feet planted.","Stand tall without forcing depth."],120)
    static let lunge = ex("Reverse lunge","Glutes / quads",8,12,0,0,"bodyweight",["Step back and lower with control.","Hold a stable support if needed.","Return to standing; count each side."],120)
    static let bridge = ex("Bodyweight glute bridge","Glutes",10,20,0,0,"bodyweight",["Lie with knees bent.","Lift hips using glutes without arching back.","Lower slowly."])
    static let heel = ex("Heel-dig bridge","Hamstrings",8,15,0,0,"bodyweight",["Lie with heels planted farther from hips.","Press heels down and lift hips gently.","Keep ribs down; stop if back hurts."])
    static let calf = ex("Bodyweight calf raise","Calves",12,25,0,0,"bodyweight",["Hold a wall for balance.","Rise onto toes; lower slowly.","Progress to one leg when ready."])
    static let curl = ex("Dumbbell curl","Biceps",8,15,10,2.5,"lbs / hand",["Keep upper arms steady.","Curl without swinging.","Lower to comfortable elbow extension."])
    static let bandCurl = ex("Resistance-band curl","Biceps",10,20,0,0,"bodyweight",["Stand securely on band and inspect it first.","Keep elbows by sides.","Curl and lower under control."])
    static let dbTri = ex("Dumbbell overhead triceps extension","Triceps",10,15,10,2.5,"total lbs",["Hold a light dumbbell securely with both hands.","Bend elbows comfortably overhead.","Extend without arching back."])
    static let closePush = ex("Close-grip incline push-up","Triceps",6,15,0,0,"bodyweight",["Use a stable raised surface or wall.","Hands slightly narrower than shoulders.","Keep elbows near torso and press smoothly."])
    static let dbRear = ex("Bent-over dumbbell reverse fly","Rear delts",12,20,5,2.5,"lbs / hand",["Hinge comfortably, or support chest if available.","Sweep arms outward with soft elbows.","Avoid shrugging or swinging."])
    static let wallY = ex("Wall slide","Shoulder mobility",8,12,0,0,"bodyweight",["Stand with back near wall.","Slide arms upward within comfortable range.","Keep ribs relaxed; this is mobility, not heavy hypertrophy."])
    static let dbOver = ex("Dumbbell shoulder press","Front delts",8,12,10,2.5,"lbs / hand",["Brace with wrists over elbows.","Press overhead in a comfortable path.","Lower under control."],120)
    static let seatedCurl = ex("Seated leg curl","Hamstrings",10,15,20,5,"stack lbs",["Align knee with machine pivot.","Secure thigh pad and curl smoothly.","Return slowly without lifting hips."])
    static let extensionLeg = ex("Leg extension","Quadriceps",10,15,20,5,"stack lbs",["Align knees with machine pivot.","Extend smoothly within pain-free range.","Lower under control."])
    static let dbIncline = ex("Incline dumbbell press","Upper chest",8,12,10,2.5,"lbs / hand",["Set bench to a low incline.","Lower dumbbells with wrists stacked.","Press without bouncing or excessive arching."],120)
    static let inclinePush = ex("Feet-elevated push-up","Upper chest",6,15,0,0,"bodyweight",["Only use a stable low support if standard push-ups are easy.","Keep body straight and lower smoothly.","Use regular push-ups if needed."],120)
    static let catalog:[String:[Candidate]] = [
        "chest":[.init(Plan.incline,[.smith,.inclineBench]),.init(dbIncline,[.dumbbells,.inclineBench]),.init(Plan.days[0].exercises[4],[.chestPress]),.init(dbPress,[.dumbbells]),.init(pushup)],
        "vertical pull":[.init(Plan.days[3].exercises[0],[.cables]),.init(Plan.days[0].exercises[1],[.pulldown]),.init(pullup,[.pullup])],
        "row":[.init(Plan.row,[.dumbbells,.inclineBench]),.init(dbRow,[.dumbbells]),.init(bandRow,[.bands])],
        "side delts":[.init(Plan.lateral,[.cables]),.init(dbLateral,[.dumbbells])],
        "rear delts":[.init(Plan.rear,[.pecDeck]),.init(dbRear,[.dumbbells])],
        "shoulder press":[.init(dbOver,[.dumbbells])],
        "biceps":[.init(Plan.days[0].exercises[7],[.cables]),.init(curl,[.dumbbells]),.init(bandCurl,[.bands])],
        "triceps":[.init(Plan.tri,[.cables]),.init(dbTri,[.dumbbells]),.init(closePush)],
        "quads":[.init(Plan.leg,[.legPress]),.init(Plan.days[4].exercises[0],[.dumbbells]),.init(squat)],
        "quad isolation":[.init(extensionLeg,[.legExtension])],
        "hinge":[.init(Plan.rdl,[.dumbbells]),.init(heel)],
        "hamstrings":[.init(seatedCurl,[.legCurl]),.init(Plan.slide,[.sliders]),.init(heel)],
        "glutes":[.init(Plan.split,[.bench]),.init(Plan.days[4].exercises[2],[.dumbbells]),.init(lunge),.init(bridge)],
        "calves":[.init(Plan.calf,[.dumbbells]),.init(calf)],
        "abs":[.init(Plan.crunch,[.cables]),.init(Plan.reverse)],
        "core":[.init(Plan.dead),.init(Plan.days[4].exercises[7])],
        "grip":[.init(Plan.days[4].exercises[6],[.dumbbells])]
    ]
    static func slots(_ p:TrainingPreferences) -> [PlanSlot] {
        let lifts=weekdays.filter{p.schedule[$0] == .gym || p.schedule[$0] == .home}
        var result:[PlanSlot]=[]
        for (i,d) in lifts.enumerated() {
            let gear=p.schedule[d] == .gym ? p.gym:p.home
            let upper=["chest","vertical pull","row","side delts","rear delts","triceps","biceps","abs","shoulder press"]
            let lower=["quads","hinge","glutes","hamstrings","calves","core","quad isolation","grip"]
            // Every full-body day starts with compound movements; vary accessory emphasis.
            let fullA=["quads","chest","row","hinge","abs","side delts","calves","triceps","vertical pull","biceps","glutes","rear delts","hamstrings","core","shoulder press","grip"]
            let fullB=["glutes","vertical pull","chest","hamstrings","abs","calves","biceps","rear delts","row","quads","side delts","triceps","core","hinge","shoulder press","grip"]
            var groups = lifts.count >= 4 ? (i%2==0 ? upper:lower) : (i%2==0 ? fullA:fullB)
            if p.primaryGoal == .aesthetic || p.primaryGoal == .hybrid {
                if lifts.count >= 4 && i%2 == 0 {groups=["chest","vertical pull","side delts","row","abs","rear delts","triceps","biceps","shoulder press"]}
                else if lifts.count < 4 {groups = i%2==0 ? ["quads","chest","vertical pull","hinge","side delts","abs","row","calves","triceps","biceps","rear delts","glutes","hamstrings","core"] : ["glutes","row","chest","hamstrings","abs","side delts","calves","vertical pull","biceps","triceps","rear delts","quads","hinge","core"]}
            }
            if p.primaryGoal == .strength || (p.primaryGoal == nil && p.effectiveGoals.contains(.strength)),let at=groups.firstIndex(of:"hinge"),at>1 { groups.remove(at:at);groups.insert("hinge",at:1) }
            if p.effectiveGoals.contains(.core) { if let at=groups.firstIndex(of:"abs"),at>3 { groups.remove(at:at);groups.insert("abs",at:3) } else if !groups.contains("abs") { groups.insert("abs",at:min(4,groups.count)) } }
            // Promote sport-relevant accessories within the existing split, after main priorities.
            let sportOrder=p.selectedSports.flatMap(\.eventFocus);let sportFocus=Set(sportOrder)
            if !sportFocus.isEmpty && groups.count>4 {
                let head=Array(groups.prefix(4));let tail=Array(groups.dropFirst(4))
                groups=head+tail.filter{sportFocus.contains($0)}.sorted{(sportOrder.firstIndex(of:$0) ?? 999)<(sportOrder.firstIndex(of:$1) ?? 999)}+tail.filter{!sportFocus.contains($0)}
            }
            let focus=Set((p.focusMuscles ?? []).flatMap(\.groups))
            if !focus.isEmpty {
                // Preserve essential compounds; move priority accessories forward, add abs on lower days if requested.
                if focus.contains("abs") && !groups.contains("abs") {groups.append("abs")}
                let head=Array(groups.prefix(3)), tail=Array(groups.dropFirst(3))
                groups=head+tail.filter{focus.contains($0)}+tail.filter{!focus.contains($0)}
            }
            let liftMinutes = p.minutes - cardioMinutes(p,day:d)
            let maxExercises = liftMinutes <= 20 ? 3 : liftMinutes <= 30 ? 4 : liftMinutes <= 45 ? 6 : liftMinutes <= 60 ? 8 : 9
            var seen=Set<String>(); var count=0
            for group in groups {
                let candidates=(catalog[group] ?? []).filter{ $0.required.isSubset(of:gear) && !p.avoid.contains($0.exercise.name) && !seen.contains($0.exercise.name) }
                guard !candidates.isEmpty else { continue }
                result.append(PlanSlot(day:d,group:group,candidates:candidates));seen.insert(candidates[0].exercise.name);count+=1
                if count>=maxExercises { break }
            }
        }
        return result
    }
    static func build(_ p:TrainingPreferences, selections:[String:String]=[:], origin:String="Built for your goal and equipment") -> PlanResult {
        let slots=slots(p); let lifts=weekdays.filter{p.schedule[$0] == .gym || p.schedule[$0] == .home}; var warnings:[String]=[]
        let days=weekdays.map { d -> DayPlan in
            let type=p.schedule[d] ?? .rest
            let gear=type == .gym ? p.gym:p.home
            let mode=gear.contains(.bike) ? "cycling":gear.contains(.treadmill) ? "treadmill walking":"brisk walking"
            if type == .rest { return DayPlan(weekday:d,name:"Recovery",location:"Home",symbol:"moon.stars.fill",minutes:0,exercises:[],cardio:0,note:"Optional gentle walk and mobility.") }
            if type == .cardio { let m=min(p.minutes,p.primaryGoal == .endurance ? (p.beginner ? 30:50) : (p.beginner ? 25:40)); return DayPlan(weekday:d,name:"Aerobic endurance",location:"Home",symbol:"heart.fill",minutes:m,exercises:[],cardio:m,note:"\(mode.capitalized) at conversational pace, including warm-up and cool-down.") }
            let daySlots=slots.filter{$0.day==d};var used=Set<String>();var exercises:[Exercise]=[]
            for slot in daySlots {
                let available=slot.candidates.filter{!used.contains($0.exercise.name)}
                guard let chosen=available.first(where:{$0.exercise.name == selections[slot.key]}) ?? available.first else { continue }
                used.insert(chosen.exercise.name);let e=chosen.exercise
                let strength=(p.primaryGoal == .strength || (p.primaryGoal == nil && p.effectiveGoals.contains(.strength))) && ["chest","row","quads","hinge","vertical pull"].contains(slot.group) && e.increment>0
                let supportStrength=p.primaryGoal != nil && p.primaryGoal != .strength && p.effectiveGoals.contains(.strength) && ["row","hinge"].contains(slot.group) && e.increment>0
                let sets=(p.beginner || p.demandingPractice(d)) ? 2 : (p.minutes-cardioMinutes(p,day:d)<=45 || (!p.effectiveGoals.contains(.muscle) && !p.effectiveGoals.contains(.strength)) ? 2:3)
                exercises.append(Exercise(name:e.name,muscle:e.muscle,sets:sets,low:strength ? 5:(supportStrength ? 6:e.low),high:strength ? 8:(supportStrength ? 10:e.high),weight:e.weight,increment:e.increment,unit:e.unit,rest:(strength || supportStrength) ? 150:e.rest,cues:e.cues))
            }
            let i=lifts.firstIndex(of:d) ?? 0
            let name=lifts.count>=4 ? (i%2==0 ? "Upper body":"Lower body") : "Full body"
            let cardio=cardioMinutes(p,day:d)
            return DayPlan(weekday:d,name:name+" \(i+1)"+(cardio>0 ? " + cardio":""),location:type == .gym ? "Gym":"Home",symbol:"dumbbell.fill",minutes:p.minutes,exercises:exercises,cardio:cardio,note:"Warm up and test each load. Stop each set with 2–3 good reps left. \(cardio>0 ? "Finish with \(cardio) min of conversational \(mode), or separate the sessions if preferred.":"")")
        }
        if lifts.isEmpty { warnings.append("No lifting days selected. Add resistance training days if muscle or strength is a goal.") }
        if lifts.count==1 { warnings.append("One lifting day is a useful start; two or more may improve full-body training coverage.") }
        if lifts.count>4 { warnings.append("Five or more lifting days may be demanding. Keep volume modest and add recovery as needed.") }
        let muscles=Set(days.flatMap(\.exercises).map(\.muscle))
        if !lifts.isEmpty && !muscles.contains("Lats") { warnings.append("No vertical pulling exercise fits your plan. A secure pull-up bar, cable station or pulldown machine can improve lat coverage.") }
        if !lifts.isEmpty && !muscles.contains("Upper back") { warnings.append("No rowing movement fits your plan. Add dumbbells or bands for back training.") }
        if !lifts.isEmpty && !muscles.contains("Chest") && !muscles.contains("Upper chest") { warnings.append("Direct chest training is missing from the selected schedule and equipment.") }
        if !lifts.isEmpty && !muscles.contains("Calves") { warnings.append("Direct calf work did not fit the selected time or exercise exclusions.") }
        if !lifts.isEmpty && !muscles.contains("Side delts") { warnings.append("Side-delt isolation is missing. Dumbbells or cables would help.") }
        if !lifts.isEmpty && !muscles.contains("Abs") { warnings.append("Add a short core session if your current time or exercise exclusions prevent direct abdominal training.") }
        if p.schedule.values.allSatisfy({$0 != .rest}) { warnings.append("No full rest day selected. Consider one each week.") }
        for sport in p.selectedSports {warnings.append("\(sport.sport.rawValue): \(sport.conditioning)")}
        if p.selectedSports.contains(where:{!$0.days.isEmpty}) {
            warnings.append("Sport practice is additional training, not automatically counted as cardio. Demanding practice days use lower lifting volume; keep cardio easy and adjust if recovery suffers.")
            if !weekdays.contains(where:{day in p.schedule[day] == .rest && !p.selectedSports.contains(where:{$0.days.contains(day)})}) {warnings.append("No day free from both planned training and sport practice. Consider a recovery day.")}
        }
        if p.minutes<=30 && !lifts.isEmpty { warnings.append("Short sessions prioritize a few movements. Accessory coverage may be limited.") }
        warnings += Evidence.planGuidance(days,adult:(p.fitnessProfile?.age ?? 18)>=18,beginner:p.beginner)
        return PlanResult(days:days,warnings:warnings,origin:origin,resolvedSchedule:p.schedule,resolvedMixedCardioDays:p.mixedCardioDays)
    }
}
struct SupplementItem: Identifiable, Hashable {
    var id:String { name };let name:String;let label:String;let guidance:String
}
enum Supplements {
    static func guide(_ p:TrainingPreferences) -> [SupplementItem] {
        guard p.supplements else {return []}
        guard p.adultConfirmed && !p.healthConcerns && (p.fitnessProfile?.age ?? 18)>=18 else {return [.init(name:"Discuss with a clinician",label:"Safety first",guidance:"If under 18, pregnant, taking medication or managing a medical condition, ask a qualified clinician or pharmacist before choosing supplements. Food and training remain the foundation.")]}
        var items:[SupplementItem]=[]
        if p.effectiveGoals.contains(.muscle) || p.effectiveGoals.contains(.strength) { items.append(.init(name:"Creatine monohydrate",label:"Strong evidence · optional",guidance:"For healthy adults, 3–5 g daily can support repeated high-intensity efforts and strength training. Loading and cycling are unnecessary. Possible water-weight gain or stomach upset; discuss kidney concerns with a clinician.")) }
        items.append(.init(name:"Protein powder",label:p.dietaryProteinGap ? "Useful if needed":"Food first",guidance:"Whey, soy or another suitable protein powder can fill a dietary protein gap. A typical 20–30 g protein serving is convenient, not mandatory. Check allergens and total daily intake."))
        if p.effectiveGoals.contains(.endurance) { items.append(.init(name:"Carbohydrates and electrolytes",label:p.longSweatySessions ? "Situationally useful":"Usually unnecessary for short sessions",guidance:"Water and regular meals generally suffice for short workouts. For prolonged or hot, sweaty sessions, carbohydrate and sodium replacement may help; adjust to sweat loss, weather and individual needs."));items.append(.init(name:"Beta-alanine",label:"Mixed evidence · low priority",guidance:"May help some repeated high-intensity efforts lasting a few minutes; not a basic requirement for strength or steady endurance. Tingling is common. No automatic dose recommendation.")) }
        items.append(.init(name:"Caffeine / pre-workout",label:p.stimulantSensitive ? "Skip or discuss with clinician":"Optional · not essential",guidance:"Caffeine can help some performance tasks but can worsen sleep, anxiety or palpitations. Avoid high-dose products, pure caffeine powder and combining stimulants. No dose prescribed here."))
        items.append(.init(name:"Vitamin D, iron and other micronutrients",label:"Only for a demonstrated need",guidance:"Not routine performance boosters. Discuss dietary gaps or test results with a clinician before supplementation, especially iron."))
        items.append(.init(name:"BCAAs, fat burners and testosterone boosters",label:"Not recommended",guidance:"BCAAs are usually unnecessary with adequate protein. Avoid fat burners, hormone boosters and unverified proprietary blends. Prefer third-party sport-certified products when buying optional supplements."))
        return items
    }
}

// A separate editable draft preserves exercise order and explicit user-entered targets.
struct ManualDay: Identifiable, Codable, Equatable {
    var weekday:Int; var name:String = "Recovery"; var location:String = "Home"; var minutes:Int = 45; var exercises:[Exercise] = []; var cardio:Int = 0; var note:String = ""
    var id:Int {weekday}
    init(weekday:Int) {self.weekday=weekday}
    init(_ day:DayPlan) {weekday=day.weekday;name=day.name;location=day.location;minutes=max(5,day.minutes);exercises=day.exercises;cardio=day.cardio;note=day.note}
    var plan:DayPlan {let active = !exercises.isEmpty || cardio>0;return DayPlan(weekday:weekday,name:active ? (name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "Custom workout":name):"Recovery",location:location,symbol:!exercises.isEmpty ? "dumbbell.fill":cardio>0 ? "heart.fill":"moon.stars.fill",minutes:active ? max(minutes,cardio):0,exercises:exercises,cardio:cardio,note:note)}
}
struct ManualRoutine {
    static func blank() -> [ManualDay] {CustomPlanner.weekdays.map{ManualDay(weekday:$0)}}
    static var library:[Exercise] {var seen=Set<String>();return (CustomPlanner.catalog.values.flatMap{$0.map(\.exercise)}+Plan.days.flatMap(\.exercises)).sorted{$0.name<$1.name}.filter{seen.insert($0.name).inserted}}
    static func valid(_ e:Exercise) -> Bool {!e.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && (1...10).contains(e.sets) && (1...300).contains(e.low) && e.high>=e.low && e.high<=300 && e.weight.isFinite && (0...Limits.maxLoad).contains(e.weight) && e.increment.isFinite && (0...Limits.maxLoad).contains(e.increment) && (0...600).contains(e.rest) && (e.uid.map{!$0.isEmpty && $0.count<=120} ?? true)}
    /// The identity an edited exercise keeps. A person's own exercise keeps its history when renamed; a library
    /// exercise that is renamed becomes a new exercise of their own, so it never inherits another movement's loads.
    static func identity(original:Exercise,newName:String) -> String? {
        if let uid=original.uid {return uid}
        let old=Exercise.nameKey(original.name)
        if old==Exercise.nameKey(newName) {return nil}
        if !old.isEmpty, !library.contains(where:{Exercise.nameKey($0.name)==old}) {return old}
        return "custom-"+UUID().uuidString
    }
    static func build(_ drafts:[ManualDay]) -> PlanResult? {
        guard drafts.count==7,Set(drafts.map(\.weekday))==Set(CustomPlanner.weekdays),drafts.contains(where:{!$0.exercises.isEmpty || $0.cardio>0}),drafts.allSatisfy({d in d.exercises.count<=50 && d.exercises.allSatisfy(valid) && Set(d.exercises.map(\.key)).count==d.exercises.count && Set(d.exercises.map{$0.name.lowercased()}).count==d.exercises.count && (0...240).contains(d.cardio) && (5...240).contains(d.minutes)}) else{return nil}
        let days=drafts.map(\.plan);let warnings=days.allSatisfy{!$0.exercises.isEmpty || $0.cardio>0} ? ["No full recovery day selected. Adjust workload as needed."]:[]
        return PlanResult(days:days,warnings:warnings,origin:"Your custom routine",manual:true)
    }
}

// On-demand sessions are separate from the user's saved weekly routine.
enum WorkoutDiscovery {
    static func recommended(_ p:TrainingPreferences)->[WorkoutKind] {
        switch p.primaryGoal {case .endurance:return [.running,.cycling,.walking];case .hybrid:return [.mixed,.strength,.cycling];case .general:return [.walking,.strength,.mobility];default:return [.strength,.mixed,.walking]}
    }
    static func recommendedFocus(_ p:TrainingPreferences)->[MuscleFocus] {
        let selected=(p.focusMuscles ?? []).sorted{$0.rawValue<$1.rawValue}
        if !selected.isEmpty{return Array(selected.prefix(4))}
        switch p.primaryGoal {case .aesthetic:return [.shoulders,.back,.chest,.abs];case .endurance:return [.legs,.calves,.glutes,.abs];case .strength:return [.legs,.back,.chest,.abs];case .hybrid:return [.legs,.back,.shoulders,.abs];default:return [.legs,.back,.chest,.abs]}
    }
    static func suggestions(focus:MuscleFocus?, gear:Set<Equipment>, avoid:Set<String>, limit:Int) -> [Exercise] {
        let groups=focus?.groups ?? ["chest","vertical pull","row","quads","hinge","abs","calves","side delts"]
        var seen=Set<String>();var result:[Exercise]=[]
        for group in groups {
            for candidate in (CustomPlanner.catalog[group] ?? []).filter({$0.required.isSubset(of:gear) && !avoid.contains($0.exercise.name)}).prefix((focus?.groups.count ?? 0) <= 1 && focus != nil ? 2:1) {
                let e=candidate.exercise
                if seen.insert(e.name).inserted {result.append(e)}
                if result.count>=max(1,limit) {return result}
            }
        };return result
    }
    static func day(kind:WorkoutKind, focus:MuscleFocus?, gear:Set<Equipment>, avoid:Set<String>, minutes:Int, location:String, weekday:Int, name:String?=nil) -> DayPlan {
        let duration=max(5,min(180,minutes));let cardio=kind.aerobic ? duration : kind == .mixed ? min(15,duration/3):0
        let ex=kind.timed ? []:suggestions(focus:focus,gear:gear,avoid:avoid,limit:max(1,min(8,(duration-cardio)/7)))
        return DayPlan(weekday:weekday,name:name?.isEmpty == false ? name! : (kind.timed ? kind.rawValue : focus.map{$0.rawValue+" workout"} ?? "Full-body workout"),location:location,symbol:kind.timed ? "figure.run":"dumbbell.fill",minutes:duration,exercises:ex,cardio:cardio,note:kind.timed ? "Track your activity at an appropriate intensity. Use a comfortable pace unless accustomed to harder efforts.":"Suggested equipment-compatible exercises. Start light, use controlled reps and adjust based on recovery.")
    }
}
