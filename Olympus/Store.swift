import Foundation
#if canImport(Combine)
import Combine
#endif
#if canImport(AVFoundation)
import AVFoundation
#endif

/// Whether records can currently be written to this device.
enum StorageState: Equatable {
    case ready
    /// The saved file exists but cannot be opened yet (typically the phone has not been unlocked).
    /// Changes are refused until it loads, so existing records are never replaced by an empty file.
    case waitingForUnlock
    /// The saved file is damaged and could not be copied aside. Saving is off to protect it.
    case blocked
}

@MainActor final class Store: ObservableObject {
    @Published var data = AppData() { didSet { commit(replacing: oldValue) } }
    @Published var error: String?
    /// True while the newest changes exist only in memory because the last write failed.
    @Published private(set) var unsaved = false
    @Published private(set) var storage: StorageState = .ready
    let local: LocalFile
    private var adopting = false
    #if canImport(AVFoundation)
    private let speaker = AVSpeechSynthesizer()
    #endif
    #if canImport(AVFoundation) && os(iOS)
    private let speechEnd = SpeechEnd()
    /// Cues asked for and not yet finished. The audio session is released when this returns to zero.
    private var cues = 0
    #endif

    init(local: LocalFile = .standard) {
        self.local = local
        #if DEBUG
        // UI tests pass this launch argument to start from an empty install. Compiled out of release builds.
        if ProcessInfo.processInfo.arguments.contains("-olympus-reset") { try? FileManager.default.removeItem(at: local.folder) }
        #endif
        #if canImport(AVFoundation) && os(iOS)
        speechEnd.store = self; speaker.delegate = speechEnd
        #endif
        open()
    }

    /// Load saved records. Safe to call again after `waitingForUnlock`.
    private func open() {
        switch local.load() {
        case .empty:
            storage = .ready
        case .ok(let saved):
            storage = .ready; adopt(saved)
        case .restoredPrevious(let saved, let preserved):
            storage = .ready; adopt(saved)
            error = "Your saved data was damaged, so Olympus loaded the copy from your previous session. Anything logged since then may be missing." + (preserved.map { " The damaged file was kept as \($0); you can export it under Coach > Data." } ?? "")
        case .unreadable(let preserved):
            storage = .ready
            error = "Saved data could not be loaded. The original was kept as \(preserved); export it under Coach > Data, or restore a known good backup."
        case .unavailable:
            storage = .waitingForUnlock
        case .blocked:
            storage = .blocked; unsaved = true
            error = "Saved data could not be loaded or copied aside. Saving is off to protect the original file."
        }
    }
    private func adopt(_ saved: AppData) { adopting = true; data = Self.upgraded(saved); adopting = false }
    /// Records brought up to the current format. Falls back to the records as saved if an upgrade step would not validate.
    static func upgraded(_ saved: AppData) -> AppData { let next = MealLog.migrate(saved); return BackupValidation.valid(next) ? next : saved }

    /// Try again to load records that were not readable at launch. Call when the app becomes active.
    func reopenIfNeeded() { if storage == .waitingForUnlock { open() } }

    /// Every change to `data` passes through here.
    private func commit(replacing old: AppData) {
        guard !adopting else { return }
        if storage == .waitingForUnlock {
            adopting = true; data = old; adopting = false
            error = "Olympus cannot open your saved data until this iPhone has been unlocked once after restarting. Nothing was changed."
            return
        }
        // Never keep a state that could not be loaded again after the next launch.
        guard BackupValidation.valid(data) else {
            adopting = true; data = old; adopting = false
            error = "That change was outside the range Olympus can save, so it was not applied. Your other records are unaffected."
            return
        }
        save()
    }
    private func save() {
        guard storage == .ready else { return }
        do { try local.write(data); unsaved = false }
        catch {
            if !unsaved { self.error = "Could not save your data: \(error.localizedDescription) Your latest changes are still in memory and Olympus will keep trying. Free up storage and keep the app open." }
            unsaved = true
        }
    }
    /// Write again after a failed save. Call when the app becomes active or moves to the background.
    func retrySave() { if unsaved, storage == .ready { save() } }

    /// Delete every record Olympus holds on this device, including safety copies. Not possible during a workout.
    @discardableResult func eraseEverything() -> Bool {
        guard storage == .ready, data.active == nil else { return false }
        data = AppData()
        guard !unsaved else { return false }
        local.eraseSafetyCopies(); return true
    }

    /// Replace all records with a validated backup. Returns false and changes nothing if that is not possible now.
    @discardableResult func restore(_ backup: AppData) -> Bool {
        guard storage == .ready, data.active == nil, BackupValidation.valid(backup) else { return false }
        data = Self.upgraded(backup); return true
    }
    var days: [DayPlan] { data.customPlan?.days ?? Plan.days }
    var today: DayPlan { data.dayOverrides?[key()] ?? days.first { $0.weekday == Calendar.current.component(.weekday, from: Date()) } ?? days[0] }
    func key(_ date:Date = Date()) -> String { DayKey.make(date) }
    func previous(_ e:Exercise) -> [LiftSet]? { ExerciseHistory.previous(data.logs,for:e) }
    func recommendation(_ e:Exercise) -> Double { let raw = previous(e).map{Progression.next(exercise:e,previous:$0)} ?? data.startingLoads?[e.key] ?? data.startingLoads?[e.name] ?? (data.customPlan?.manual == true ? e.weight : (data.fitnessProfile ?? FitnessProfile()).trial(e)); return Limits.load(raw) ?? 0 }
    func setStarting(_ e:Exercise,_ value:Double){guard value>=0,let value=Limits.load(value) else{return};var loads=data.startingLoads ?? [:];loads[e.key]=value;if e.key != e.name{loads.removeValue(forKey:e.name)};data.startingLoads=loads}
    func applyLoad(_ e:Exercise,_ value:Double){guard value>=0,let value=Limits.load(value) else{return};if previous(e)==nil{setStarting(e,value)};guard var sets=data.active?.sets[e.id] else{return};for i in sets.indices where !sets[i].done{sets[i].weight=value};data.active?.sets[e.id]=sets}
    var activeDay:DayPlan? {guard let a=data.active else{return nil};return a.snapshot ?? days.first{$0.weekday==a.day}}
    func start(_ day:DayPlan,kind:WorkoutKind?=nil,adHoc:Bool=false) { guard data.active == nil,day.minutes>0 else { return }; var sets:[String:[LiftSet]] = [:]; for e in day.exercises { let easy=day.name.hasSuffix(" · Easy");let load=easy ? max(0,(previous(e)?.last(where:{$0.done})?.weight ?? recommendation(e))-e.increment):recommendation(e);let last=previous(e)?.filter(\.done) ?? [];sets[e.id] = (0..<(data.profile.beginner && data.customPlan?.manual != true ? min(2,e.sets):e.sets)).map{i in let reps=last.indices.contains(i) && abs(last[i].weight-load)<0.001 ? max(e.low,min(e.high,last[i].reps)):e.low;return LiftSet(weight:load,reps:reps,reserve:easy ? 4:3)} }; data.active = ActiveSession(day:day.weekday,date:Date(),sets:sets,snapshot:day,activity:kind ?? (day.exercises.isEmpty ? (day.cardio>0 ? (day.note.lowercased().contains("cycling") ? .cycling:.walking):.mobility) : day.cardio>0 ? .mixed:.strength),adHoc:adHoc); speak("Starting \(day.name).") }
    func update(_ exercise:String,_ set:LiftSet) { guard let set = Limits.set(set), var active = data.active, let index = active.sets[exercise]?.firstIndex(where:{$0.id == set.id}) else { return }; active.sets[exercise]?[index] = set; active.lastActivity = Date(); data.active = active }
    func finish(energy:Double?=nil) { guard let completed=SessionCommit.finish(data,at:Date(),energy:energy) else{return}; data=completed; speak("Workout saved. Great work.") }
    func setRest(_ date:Date?){if data.active != nil{data.active?.restUntil=date}}
    /// Add an optional body-weight reading. False when the number cannot be real; nothing is changed then.
    @discardableResult func logWeight(_ value:Double,on date:Date=Date())->Bool{guard let next=BodyWeight.adding(value,kg:data.unitKG == true,on:date,to:data.bodyWeights ?? [],now:Date(),calendar:.current) else{return false};data.bodyWeights=next;return data.bodyWeights==next}
    func removeWeight(_ id:UUID){guard data.bodyWeights?.contains(where:{$0.id==id}) == true else{return};data.bodyWeights?.removeAll{$0.id==id}}
    /// Drop a session with nothing recorded in it (started by accident). One with a completed set or logged cardio has to be saved instead.
    @discardableResult func discardActive()->Bool{guard let a=data.active,SessionCommit.untouched(a) else{return false};data.active=nil;return data.active==nil}
    func portion(_ meal:Meal,_ date:Date)->Double {data.mealPortions?[key(date)]?[meal.id] ?? 1}
    func setPortion(_ meal:Meal,_ date:Date,_ value:Double){guard value.isFinite,(0.25...4).contains(value) else{return};var all=data.mealPortions ?? [:];all[key(date),default:[:]][meal.id]=value;data.mealPortions=all}
    func totals(_ date:Date)->MealTotals {let k=key(date);return MealTotals.calculate(meals:meals(date),logged:data.meals[k] ?? [],portions:data.mealPortions?[k] ?? [:],extra:data.extraFoods?[k] ?? [])}
    @discardableResult func addFood(_ food:ExtraFood,_ date:Date)->Bool {
        var item=food;item.name=Limits.name(food.name)
        var all=data.extraFoods ?? [:];let k=key(date)
        guard !item.name.isEmpty,all[k,default:[]].count<Limits.maxFoodsPerDay else{return false}
        all[k,default:[]].append(item);data.extraFoods=all
        return data.extraFoods?[k]?.contains{$0.id==item.id} == true
    }
    /// Keep a food as a favourite portion. False when it could not be kept.
    @discardableResult func saveFavorite(_ food:ExtraFood)->Bool {
        var item=food;item.name=Limits.name(food.name)
        var items=data.savedFoods ?? []
        guard !item.name.isEmpty,items.count<Limits.maxSavedFoods else{return false}
        items.append(item);data.savedFoods=items
        return data.savedFoods?.contains{$0.id==item.id} == true
    }
    func removeFood(_ id:UUID,_ date:Date){var all=data.extraFoods ?? [:];all[key(date)]?.removeAll{$0.id==id};data.extraFoods=all}
    func useToday(_ day:DayPlan){guard data.active==nil else{return};var overrides=data.dayOverrides ?? [:];overrides[key()]=QuickPlan.move(day,to:today.weekday);data.dayOverrides=overrides}
    func clearToday(){guard data.active==nil else{return};data.dayOverrides?.removeValue(forKey:key())}
    func replaceUpcoming(_ old:Exercise,_ new:Exercise)->Bool {guard var active=data.active,let day=activeDay,let sets=active.sets[old.id],!sets.contains(where:{$0.done}),let replaced=QuickPlan.replace(day,old:old,new:new),let e=replaced.exercises.first(where:{$0.name==new.name}) else{return false};active.snapshot=replaced;active.sets.removeValue(forKey:old.id);active.sets[e.id]=(0..<sets.count).map{_ in LiftSet(weight:recommendation(e),reps:e.low)};data.active=active;return true}
    func speak(_ text:String) {
        guard data.profile.audio else {return}
        #if canImport(AVFoundation) && os(iOS)
        // Activating the audio session can block for seconds, or indefinitely with no audio route.
        // It must never hold up the tap that started or finished a workout, so it runs off the main thread.
        cues += 1
        Self.audioQueue.async {
            let audio = AVAudioSession.sharedInstance()
            // Through headphones a cue always plays, and music is lowered while it speaks. Through the phone's own
            // speaker it follows the silent switch, so a silenced phone stays silent in the gym.
            let ownSpeaker = audio.currentRoute.outputs.allSatisfy { $0.portType == .builtInSpeaker || $0.portType == .builtInReceiver }
            if ownSpeaker { try? audio.setCategory(.ambient) } else { try? audio.setCategory(.playback,mode:.spokenAudio,options:[.duckOthers]) }
            try? audio.setActive(true)
            Task { @MainActor [weak self] in self?.utter(text) }
        }
        #endif
    }
    #if canImport(AVFoundation) && os(iOS)
    private static let audioQueue = DispatchQueue(label:"olympus.audio-session",qos:.userInitiated)
    private func utter(_ text:String) { guard data.profile.audio else {cueEnded();return}; let u = AVSpeechUtterance(string:text); u.rate = AVSpeechUtteranceDefaultSpeechRate; speaker.speak(u) }
    /// A cue finished or was cancelled. After the last one, hand the audio back so music returns to full volume.
    fileprivate func cueEnded() {
        cues = max(0, cues - 1)
        guard cues == 0 else { return }
        Self.audioQueue.async { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }
    #endif
    func meals(_ date:Date) -> [Meal] { MealLog.resolved(data,key:key(date),weekday:DayKey.calendar().component(.weekday,from:date)) }
    func swap(_ meal:Meal,_ date:Date) { var copy = data; if MealLog.swap(&copy,meal:meal,key:key(date)) { data = copy } }
    func saveRecipe(_ recipe:PersonalRecipe) {guard recipe.valid else{return}; var recipes=data.personalRecipes ?? []; if let i=recipes.firstIndex(where:{$0.id==recipe.id}) {recipes[i]=recipe} else {recipes.append(recipe)};data.personalRecipes=recipes}
    @discardableResult func assignRecipe(_ recipe:PersonalRecipe,slot:String,date:Date,confirmed:Bool=false)->RecipeAssignment {
        let k=key(date)
        let outcome=RecipeRules.assignment(recipe,slot:slot,meals:meals(date),logged:data.meals[k] ?? [],prefs:data.foodPreferences ?? FoodPreferences(),confirmed:confirmed)
        guard let meal=outcome.meal else{return outcome.result}
        var selected=data.recipeSelections ?? [:];selected[k,default:[:]][slot]=meal;data.recipeSelections=selected
        return data.recipeSelections?[k]?[slot]==meal ? .added : .notReady
    }
    func toggleMeal(_ meal:Meal,_ date:Date) { var copy = data; MealLog.toggle(&copy,meal:meal,key:key(date)); data = copy }
}

#if canImport(AVFoundation) && os(iOS)
/// Tells the store when a spoken cue has ended. The callbacks may arrive on any thread.
private final class SpeechEnd: NSObject, AVSpeechSynthesizerDelegate {
    weak var store: Store?
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { Task { @MainActor [weak self] in self?.store?.cueEnded() } }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { Task { @MainActor [weak self] in self?.store?.cueEnded() } }
}
#endif
