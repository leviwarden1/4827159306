import Foundation
import HealthKit
import Combine

@MainActor final class Health: NSObject, ObservableObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    let store = HKHealthStore()
    @Published var bpm: Double?; @Published var heartDate: Date?; @Published var source = "No reading"; @Published var status = "Not connected"; @Published var running = false; @Published var energy: Double?
    @Published var resting: Double?; @Published var hrv: Double?; @Published var sleep: Double?; @Published var vo2: Double?
    /// Daily step totals for about the last five weeks, as Apple Health reports them. Days with no reading are absent.
    @Published var stepDays: [StepDay] = []
    private var session: HKWorkoutSession?; private var builder: HKLiveWorkoutBuilder?; private var query: HKObserverQuery?
    /// False once the person turns Apple Health off in the app. Answers to questions asked before that are dropped.
    private var connected = false
    private let heart = HKQuantityType.quantityType(forIdentifier:.heartRate)!
    private let beat = HKUnit.count().unitDivided(by:.minute())
    func authorize() async {
        guard HKHealthStore.isHealthDataAvailable() else {status = "HealthKit unavailable";return}
        let ids:[HKQuantityTypeIdentifier] = [.heartRate,.activeEnergyBurned,.restingHeartRate,.heartRateVariabilitySDNN,.vo2Max,.stepCount]
        var read = Set<HKObjectType>(ids.compactMap{HKQuantityType.quantityType(forIdentifier:$0)}); read.insert(HKObjectType.workoutType()); if let sleep = HKObjectType.categoryType(forIdentifier:.sleepAnalysis){read.insert(sleep)}
        do { try await store.requestAuthorization(toShare:[HKObjectType.workoutType(),heart,HKQuantityType.quantityType(forIdentifier:.activeEnergyBurned)!],read:read); connected = true; status = "Permission request complete"; refresh(); observe() } catch {status = error.localizedDescription}
    }
    private func observe() { guard query == nil else{return}; let q = HKObserverQuery(sampleType:heart,predicate:nil){[weak self] _,completion,_ in Task { @MainActor in self?.refreshHeart(); completion() }}; query=q;store.execute(q) }
    func disconnect() { connected = false; if let query {store.stop(query)}; query=nil; bpm=nil; heartDate=nil; resting=nil;hrv=nil;sleep=nil;vo2=nil;energy=nil;stepDays=[];source="No reading";status="Disconnected in app" }
    func refreshHeart() { guard !running else{return}; let q = HKSampleQuery(sampleType:heart,predicate:nil,limit:1,sortDescriptors:[NSSortDescriptor(key:HKSampleSortIdentifierEndDate,ascending:false)]){[weak self] _,samples,error in guard error == nil else{return}; let s = samples?.first as? HKQuantitySample; Task { @MainActor in guard let self, self.connected, !self.running else{return}; guard let s else{self.bpm=nil;self.heartDate=nil;self.source="No reading";return}; self.bpm=s.quantity.doubleValue(for:self.beat); self.heartDate=s.endDate;self.source=s.sourceRevision.source.name }};store.execute(q) }
    func refresh() { refreshHeart(); refreshSteps(); latest(.restingHeartRate,unit:beat){self.resting=$0};latest(.heartRateVariabilitySDNN,unit:.secondUnit(with:.milli)){self.hrv=$0};latest(.vo2Max,unit:HKUnit(from:"ml/kg*min")){self.vo2=$0}; guard let type = HKObjectType.categoryType(forIdentifier:.sleepAnalysis) else{return}; let end=Date();let start=end.addingTimeInterval(-86400); let p=HKQuery.predicateForSamples(withStart:start,end:end); store.execute(HKSampleQuery(sampleType:type,predicate:p,limit:HKObjectQueryNoLimit,sortDescriptors:nil){[weak self] _,samples,_ in let intervals=(samples as? [HKCategorySample] ?? []).filter{[1,3,4,5].contains($0.value)}.map{(max($0.startDate,start),min($0.endDate,end))}.filter{$0.1 > $0.0}.sorted{$0.0 < $1.0};var total=0.0;var last:Date?;for (a,b) in intervals { let from=max(a,last ?? a);total += max(0,b.timeIntervalSince(from));last=max(b,last ?? b) };Task { @MainActor in guard let self, self.connected else{return}; self.sleep=intervals.isEmpty ? nil:total/3600 }}) }
    /// Step totals for each of the last 36 days. Read only; nothing is written and nothing is kept in Olympus's own file.
    private func refreshSteps() {
        guard let type=HKQuantityType.quantityType(forIdentifier:.stepCount) else{return}
        let calendar=Calendar.current;let now=Date();let today=calendar.startOfDay(for:now)
        guard let start=calendar.date(byAdding:.day,value:-36,to:today) else{return}
        let q=HKStatisticsCollectionQuery(quantityType:type,quantitySamplePredicate:HKQuery.predicateForSamples(withStart:start,end:now),options:.cumulativeSum,anchorDate:today,intervalComponents:DateComponents(day:1))
        q.initialResultsHandler={[weak self] _,results,error in
            guard error == nil,let results else{return}
            var days:[StepDay]=[]
            results.enumerateStatistics(from:start,to:now){s,_ in if let sum=s.sumQuantity(){days.append(StepDay(day:s.startDate,steps:Int(sum.doubleValue(for:.count()))))}}
            let found=days
            Task { @MainActor in guard let self, self.connected else{return}; self.stepDays=found }
        }
        store.execute(q)
    }
    private func latest(_ id:HKQuantityTypeIdentifier,unit:HKUnit,apply:@escaping (Double?)->Void){ guard let t=HKQuantityType.quantityType(forIdentifier:id) else{return};store.execute(HKSampleQuery(sampleType:t,predicate:nil,limit:1,sortDescriptors:[NSSortDescriptor(key:HKSampleSortIdentifierEndDate,ascending:false)]){[weak self] _,samples,error in guard error == nil else{return};let value=(samples?.first as? HKQuantitySample)?.quantity.doubleValue(for:unit);Task { @MainActor in guard let self, self.connected else{return}; apply(value) }}) }
    func start(kind:WorkoutKind, location:String) async { guard !running,session == nil else{return}; do { let config=HKWorkoutConfiguration();switch kind {case .strength:config.activityType = .traditionalStrengthTraining;case .mixed:config.activityType = .crossTraining;case .running:config.activityType = .running;case .walking:config.activityType = .walking;case .cycling:config.activityType = .cycling;case .swimming:config.activityType = .swimming;case .rowing:config.activityType = .rowing;case .hiking:config.activityType = .hiking;case .elliptical:config.activityType = .elliptical;case .stairs:config.activityType = .stairClimbing;case .pilates:config.activityType = .pilates;case .dance:config.activityType = .socialDance;case .yoga:config.activityType = .yoga;case .mobility:config.activityType = .flexibility;case .intervals:config.activityType = .highIntensityIntervalTraining;case .sport,.other:config.activityType = .other};config.locationType = location=="Outdoors" ? .outdoor:location=="Gym" ? .indoor:.unknown;let s=try HKWorkoutSession(healthStore:store,configuration:config); let b=s.associatedWorkoutBuilder();b.dataSource=HKLiveWorkoutDataSource(healthStore:store,workoutConfiguration:config);s.delegate=self;b.delegate=self;session=s;builder=b;let now=Date();bpm=nil;heartDate=nil;energy=nil;source="Workout sensor";s.startActivity(with:now);running=true;try await b.beginCollection(at:now);status="Workout recording" } catch {session?.end();session=nil;builder=nil;running=false;status="Health workout unavailable: \(error.localizedDescription)"} }
    /// End the Health recording. `end` is when the Olympus session really ended, which is earlier than now for a session
    /// left open and closed later. `discard` drops the recording without writing a workout to Health.
    func stop(at end:Date=Date(),discard:Bool=false) async {
        guard let s=session,let b=builder else{return}
        session=nil;builder=nil // claimed here, so a second call cannot finish the same recording twice
        s.stopActivity(with:end)
        // Health finishes collecting once the session reports that it has stopped; give it a moment rather than racing it.
        var waited=0
        while s.state != .stopped, s.state != .ended, waited<20 {try? await Task.sleep(for:.milliseconds(100));waited+=1}
        if discard {b.discardWorkout();status="Health recording discarded"}
        else {do {try await b.endCollection(at:end);let saved=try await b.finishWorkout();status=saved == nil ? "Health did not save this workout":"Workout saved to Health"}catch{status="Health save failed: \(error.localizedDescription)"}}
        s.end();running=false;refreshHeart()
    }
    nonisolated func workoutSession(_ workoutSession:HKWorkoutSession,didChangeTo toState:HKWorkoutSessionState,from fromState:HKWorkoutSessionState,date:Date) { if toState == .ended {Task { @MainActor in guard self.session === workoutSession else{return}; self.running=false;self.session=nil;self.builder=nil }} }
    nonisolated func workoutSession(_ workoutSession:HKWorkoutSession,didFailWithError error:Error) {Task { @MainActor in self.status=error.localizedDescription;self.running=false;self.session=nil;self.builder=nil}}
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder:HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ workoutBuilder:HKLiveWorkoutBuilder,didCollectDataOf collectedTypes:Set<HKSampleType>) { Task { @MainActor in guard self.builder === workoutBuilder else{return};if collectedTypes.contains(self.heart),let stats=workoutBuilder.statistics(for:self.heart),let q=stats.mostRecentQuantity(){self.bpm=q.doubleValue(for:self.beat);self.heartDate=stats.mostRecentQuantityDateInterval()?.end;self.source="Active workout sensor"};if let type=HKQuantityType.quantityType(forIdentifier:.activeEnergyBurned),collectedTypes.contains(type){self.energy=workoutBuilder.statistics(for:type)?.sumQuantity()?.doubleValue(for:.kilocalorie())} } }
}
