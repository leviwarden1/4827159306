import SwiftUI
import Combine
import WatchConnectivity
import ActivityKit

@MainActor final class WearableBridge: NSObject, ObservableObject, WCSessionDelegate {
    /// One bridge for the life of the app. It is connected when the app launches, not when a window appears:
    /// a set confirmed on the Watch can start the app in the background with no window at all.
    static let shared=WearableBridge()
    weak var store:Store?
    private var activity:Activity<LiveWorkoutAttributes>?
    private var lastState:LiveWorkoutAttributes.ContentState?
    private var watching:AnyCancellable?
    /// Live Activity changes are applied one after another, so a later state can never be overtaken by an earlier one.
    private var pending:Task<Void,Never>?
    func connect(_ store:Store){
        guard self.store == nil else{return}
        self.store=store
        // Take over the activity left by a previous launch, and remove any others, before anything can request a new one.
        let existing=Activity<LiveWorkoutAttributes>.activities
        activity=existing.first
        for extra in existing.dropFirst(){Task{await extra.end(nil,dismissalPolicy:.immediate)}}
        if WCSession.isSupported(){WCSession.default.delegate=self;WCSession.default.activate()}
        // Publishes the current records at once, then every change.
        watching=store.$data.sink{[weak self] data in self?.refresh(data)}
    }
    func refresh(_ data:AppData) {
        let snapshot=data.active?.snapshot
        let current=snapshot?.exercises.first{e in data.active?.sets[e.id]?.contains(where:{!$0.done}) == true}
        let set=current.flatMap{e in data.active?.sets[e.id]?.first(where:{!$0.done})}
        var info:[String:Any]=["active":data.active != nil,"exercise":current?.name ?? "Workout summary","workout":snapshot?.name ?? "No workout"]
        if let a=data.active {info["session"]=a.date.timeIntervalSince1970;info["restUntil"]=a.restUntil?.timeIntervalSince1970 ?? 0}
        if let set{info["setID"]=set.id.uuidString;info["weight"]=set.weight;info["reps"]=set.reps;info["unit"]=current?.unit ?? "lb"}
        if WCSession.isSupported(),WCSession.default.activationState == .activated {try? WCSession.default.updateApplicationContext(info)}
        guard let a=data.active,let snapshot else {if let activity{self.activity=nil;lastState=nil;let earlier=pending;pending=Task{await earlier?.value;await activity.end(nil,dismissalPolicy:.immediate)}};return}
        let all=a.sets.values.flatMap{$0};let state=LiveWorkoutAttributes.ContentState(exercise:current?.name ?? "Finish on iPhone",completed:all.filter(\.done).count,total:all.count,restUntil:a.restUntil)
        guard state != lastState || activity == nil else{return};lastState=state
        if let activity {let earlier=pending;pending=Task{await earlier?.value;await activity.update(ActivityContent(state:state,staleDate:nil))}}
        else if ActivityAuthorizationInfo().areActivitiesEnabled {activity=try? Activity.request(attributes:LiveWorkoutAttributes(workout:snapshot.name,began:a.date),content:ActivityContent(state:state,staleDate:nil),pushType:nil)}
    }
    nonisolated func session(_ session:WCSession,activationDidCompleteWith activationState:WCSessionActivationState,error:Error?){Task{@MainActor in if let s=self.store{self.refresh(s.data)}}}
    nonisolated func sessionDidBecomeInactive(_ session:WCSession){}
    nonisolated func sessionDidDeactivate(_ session:WCSession){session.activate()}
    nonisolated func session(_ session:WCSession,didReceiveMessage message:[String:Any],replyHandler:@escaping([String:Any])->Void){
        let id=message["setID"] as? String;let token=message["session"] as? Double;let weight=message["weight"] as? Double;let reps=message["reps"] as? Int
        Task{@MainActor in
            guard let store=self.store else{replyHandler(["ok":false]);return}
            // Wrist confirms the displayed prefilled numbers; edits and effort ratings remain on iPhone.
            switch WatchCommand.confirm(store.data,day:store.activeDay,setID:id,session:token,weight:weight,reps:reps) {
            case .rejected: replyHandler(["ok":false])
            case .alreadySaved: self.refresh(store.data);replyHandler(["ok":true]) // a repeated message: already recorded once
            case .save(let exercise,let set,let rest):
                store.update(exercise,set)
                // Only say "saved" when the store really holds the set.
                guard store.data.active?.sets[exercise]?.contains(where:{$0.id==set.id && $0.done}) == true else{replyHandler(["ok":false]);return}
                store.setRest(Date().addingTimeInterval(Double(rest)));self.refresh(store.data);replyHandler(["ok":true])
            }
        }
    }
}
