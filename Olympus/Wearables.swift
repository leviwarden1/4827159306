import SwiftUI
import WatchConnectivity
import ActivityKit

@MainActor final class WearableBridge: NSObject, ObservableObject, WCSessionDelegate {
    weak var store:Store?
    private var activity:Activity<LiveWorkoutAttributes>?
    private var lastState:LiveWorkoutAttributes.ContentState?
    func connect(_ store:Store){self.store=store;if activity == nil {activity=Activity<LiveWorkoutAttributes>.activities.first};if WCSession.isSupported(){WCSession.default.delegate=self;WCSession.default.activate()};refresh(store.data)}
    func refresh(_ data:AppData) {
        let snapshot=data.active?.snapshot
        let current=snapshot?.exercises.first{e in data.active?.sets[e.id]?.contains(where:{!$0.done}) == true}
        let set=current.flatMap{e in data.active?.sets[e.id]?.first(where:{!$0.done})}
        var info:[String:Any]=["active":data.active != nil,"exercise":current?.name ?? "Workout summary","workout":snapshot?.name ?? "No workout"]
        if let a=data.active {info["session"]=a.date.timeIntervalSince1970;info["restUntil"]=a.restUntil?.timeIntervalSince1970 ?? 0}
        if let set{info["setID"]=set.id.uuidString;info["weight"]=set.weight;info["reps"]=set.reps;info["unit"]=current?.unit ?? "lb"}
        if WCSession.isSupported(),WCSession.default.activationState == .activated {try? WCSession.default.updateApplicationContext(info)}
        guard let a=data.active,let snapshot else {if let activity{self.activity=nil;lastState=nil;Task{await activity.end(nil,dismissalPolicy:.immediate)}};return}
        let all=a.sets.values.flatMap{$0};let state=LiveWorkoutAttributes.ContentState(exercise:current?.name ?? "Finish on iPhone",completed:all.filter(\.done).count,total:all.count,restUntil:a.restUntil)
        guard state != lastState || activity == nil else{return};lastState=state
        if let activity {Task{await activity.update(ActivityContent(state:state,staleDate:nil))}}
        else if ActivityAuthorizationInfo().areActivitiesEnabled {activity=try? Activity.request(attributes:LiveWorkoutAttributes(workout:snapshot.name,began:a.date),content:ActivityContent(state:state,staleDate:nil),pushType:nil)}
    }
    nonisolated func session(_ session:WCSession,activationDidCompleteWith activationState:WCSessionActivationState,error:Error?){Task{@MainActor in if let s=self.store{self.refresh(s.data)}}}
    nonisolated func sessionDidBecomeInactive(_ session:WCSession){}
    nonisolated func sessionDidDeactivate(_ session:WCSession){session.activate()}
    nonisolated func session(_ session:WCSession,didReceiveMessage message:[String:Any],replyHandler:@escaping([String:Any])->Void){
        let id=message["setID"] as? String;let token=message["session"] as? Double
        Task{@MainActor in
            guard let store=self.store,let a=store.data.active,token==a.date.timeIntervalSince1970,let day=store.activeDay,let e=day.exercises.first(where:{a.sets[$0.id]?.contains(where:{!$0.done}) == true}),var set=a.sets[e.id]?.first(where:{!$0.done}),set.id.uuidString==id else{replyHandler(["ok":false]);return}
            // Wrist confirms the displayed prefilled numbers; edits and effort ratings remain on iPhone.
            guard let weight=message["weight"] as? Double,let reps=message["reps"] as? Int,weight==set.weight,reps==set.reps,reps>0 else{replyHandler(["ok":false]);return}
            set.done=true;set.reserve=0 // conservative unknown effort: never triggers auto-increase
            store.update(e.id,set);store.setRest(Date().addingTimeInterval(Double(e.rest)));self.refresh(store.data);replyHandler(["ok":true])
        }
    }
}
