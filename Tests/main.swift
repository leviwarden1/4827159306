import Foundation
func verify(_ condition: @autoclosure () -> Bool, _ message: String) { if !condition() { fatalError(message) } }
let lateralExercise=Plan.lateral
verify(Plan.days.count==7,"seven days")
verify(Set(Plan.days.map(\.weekday)).count==7,"unique days")
verify(Plan.days.filter{!$0.exercises.isEmpty}.count==5,"four lifting days plus ab day")
verify(Progression.next(exercise:lateralExercise,previous:nil)==5,"initial load")
let sets=(0..<4).map{_ in LiftSet(weight:5,reps:20,done:true,reserve:2)}
verify(Progression.next(exercise:lateralExercise,previous:sets)==7.5,"increase on complete")
var incomplete=sets;incomplete[2].done=false
verify(Progression.next(exercise:lateralExercise,previous:incomplete)==5,"hold partial")
var low=sets;low[2].reps=19
verify(Progression.next(exercise:lateralExercise,previous:low)==5,"hold low reps")
var failed=sets;failed[2].reserve=0
verify(Progression.next(exercise:lateralExercise,previous:failed)==5,"hold failure")
var mixed=sets;mixed[2].weight=7.5
verify(Progression.next(exercise:lateralExercise,previous:mixed)==5,"hold mixed loads")
let data=AppData();let bytes=try JSONEncoder().encode(data);let decoded=try JSONDecoder().decode(AppData.self,from:bytes)
verify(decoded.profile.protein==120,"round trip")
verify(Plan.slots.allSatisfy{slot in Plan.meals.filter{$0.slot==slot}.count>=2},"meal options")
print("10 core checks passed")

var prefs=TrainingPreferences()
let defaultPlan=CustomPlanner.build(prefs)
verify(defaultPlan.days.count==7,"custom seven days")
verify(defaultPlan.days.filter{$0.location=="Gym"}.count==2,"exact gym availability")
verify(defaultPlan.days.filter{!$0.exercises.isEmpty}.count==4,"exact lift days")
verify(defaultPlan.days.filter{$0.cardio>0}.count==2,"cardio schedule")
verify(defaultPlan.days.allSatisfy{Set($0.exercises.map(\.name)).count==$0.exercises.count},"unique exercises per day")
let slots=CustomPlanner.slots(prefs)
verify(slots.allSatisfy{s in s.candidates.allSatisfy{$0.required.isSubset(of:prefs.schedule[s.day] == .gym ? prefs.gym:prefs.home)}},"equipment filter")
if let slot=slots.first(where:{$0.candidates.count>1}) {
    let choice=slot.candidates[1].exercise.name
    let ai=CustomPlanner.build(prefs,selections:[slot.key:choice])
    verify(ai.days.first{$0.weekday==slot.day}!.exercises.contains{$0.name==choice},"allowed AI selection applied")
    let invalid=CustomPlanner.build(prefs,selections:[slot.key:"Made up dangerous exercise"])
    verify(!invalid.days.flatMap(\.exercises).contains{$0.name=="Made up dangerous exercise"},"invalid AI choice rejected")
}
prefs.home=[];prefs.gym=[];prefs.schedule=[2:.home,4:.home,6:.home,7:.cardio]
let bodyweight=CustomPlanner.build(prefs)
verify(bodyweight.days.allSatisfy{$0.location=="Home"},"no gym")
verify(bodyweight.days.flatMap(\.exercises).allSatisfy{$0.unit=="bodyweight" || $0.unit=="seconds"},"bodyweight only")
verify(bodyweight.warnings.contains{$0.contains("vertical pulling")},"missing equipment warning")
prefs.avoid=["Push-up"]
verify(!CustomPlanner.build(prefs).days.flatMap(\.exercises).contains{$0.name=="Push-up"},"exclusions honored")
prefs.supplements=true
verify(Supplements.guide(prefs).count==1,"adult screening")
prefs.adultConfirmed=true;prefs.healthConcerns=false
verify(Supplements.guide(prefs).contains{$0.name=="Creatine monohydrate"},"creatine guidance")
prefs.healthConcerns=true
verify(!Supplements.guide(prefs).contains{$0.name=="Creatine monohydrate"},"medical safety gate")
prefs.supplements=false
verify(Supplements.guide(prefs).isEmpty,"supplement opt-out")
var customData=AppData();customData.trainingPreferences=prefs;customData.customPlan=bodyweight
let roundtrip=try JSONDecoder().decode(AppData.self,from:JSONEncoder().encode(customData))
verify(roundtrip.trainingPreferences==prefs && roundtrip.customPlan?.days==bodyweight.days,"custom persistence")
var legacy=try JSONSerialization.jsonObject(with:bytes) as! [String:Any]
legacy.removeValue(forKey:"trainingPreferences");legacy.removeValue(forKey:"customPlan");legacy.removeValue(forKey:"supplementChecks")
let old=try JSONDecoder().decode(AppData.self,from:JSONSerialization.data(withJSONObject:legacy))
verify(old.customPlan==nil,"legacy migration")
print("18 additional personalization checks passed")

// v1.2: verify the priority hierarchy and frequency scheduler, not only UI labels.
var aesthetic=TrainingPreferences(); aesthetic.primaryGoal = .aesthetic; aesthetic.goals=[.endurance,.strength]; aesthetic.minutes=45
verify(aesthetic.effectiveGoals.contains(.core) && aesthetic.effectiveGoals.contains(.muscle) && aesthetic.effectiveGoals.contains(.endurance),"primary plus secondary goals")
let aestheticSlots=CustomPlanner.slots(aesthetic).filter{$0.day==2}
verify(aestheticSlots.contains{$0.group=="side delts"} && aestheticSlots.contains{$0.group=="abs"},"aesthetic priorities in limited time")
let aestheticPlan=CustomPlanner.build(aesthetic)
let aestheticChest=aestheticPlan.days.first{$0.weekday==2}!.exercises.first{$0.name==Plan.incline.name}!
var strength=aesthetic;strength.primaryGoal = .strength;strength.goals=[]
let strengthChest=CustomPlanner.build(strength).days.first{$0.weekday==2}!.exercises.first{$0.name==Plan.incline.name}!
verify(aestheticChest.high==Plan.incline.high && strengthChest.high==8 && strengthChest.low==5,"primary strength changes reps; secondary strength does not override aesthetic")
let schedule=CustomPlanner.suggestedSchedule(lifts:4,cardio:2,gym:1)
verify(schedule.values.filter{$0 == .gym}.count==1 && schedule.values.filter{$0 == .home}.count==3 && schedule.values.filter{$0 == .cardio}.count==2 && schedule.values.filter{$0 == .rest}.count==1,"exact mixed frequency")
let twoGym=CustomPlanner.suggestedSchedule(lifts:4,cardio:2,gym:2)
verify(twoGym[2] == .gym && twoGym[5] == .gym,"gym upper days preferred")
let noGym=CustomPlanner.suggestedSchedule(lifts:3,cardio:2,gym:0)
verify(noGym.values.filter{$0 == .gym}.isEmpty && noGym.values.filter{$0 == .home}.count==3,"zero gym frequency")
let allGym=CustomPlanner.suggestedSchedule(lifts:3,cardio:1,gym:3)
verify(allGym.values.filter{$0 == .gym}.count==3 && allGym.values.filter{$0 == .home}.isEmpty,"all gym lifting")
let limited=CustomPlanner.suggestedSchedule(lifts:9,cardio:9,gym:9)
verify(limited.values.filter{$0 != .rest}.count==6,"automatic scheduler caps active days")
var endurance=aesthetic;endurance.primaryGoal = .endurance;endurance.goals=[];endurance.schedule=CustomPlanner.suggestedSchedule(lifts:2,cardio:4,gym:0)
verify(CustomPlanner.build(endurance).days.filter{$0.cardio>0}.count==4,"endurance schedule")
verify(PrimaryGoal.endurance.suggestedCardio > PrimaryGoal.aesthetic.suggestedCardio,"goal-specific recommended frequency")
aesthetic.goalDescription="Balanced athletic proportions and stamina"
let encoded=try JSONEncoder().encode(aesthetic)
verify(try! JSONDecoder().decode(TrainingPreferences.self,from:encoded)==aesthetic,"new goal fields persist")
var oldPrefs=try JSONSerialization.jsonObject(with:encoded) as! [String:Any];oldPrefs.removeValue(forKey:"primaryGoal");oldPrefs.removeValue(forKey:"goalDescription")
let legacyPrefs=try JSONDecoder().decode(TrainingPreferences.self,from:JSONSerialization.data(withJSONObject:oldPrefs))
verify(legacyPrefs.primaryGoal==nil && legacyPrefs.goalDescription==nil && legacyPrefs.goals==aesthetic.goals,"v1.1 preferences load")
verify(aestheticPlan.days.first{$0.weekday==2}!.exercises.contains{$0.name==Plan.row.name && $0.high==10},"supporting strength influences rows without replacing aesthetic priorities")
print("13 goal hierarchy and scheduling checks passed")

// v1.3 — independent cardio frequency and overlapping sessions.
var mixedPrefs=TrainingPreferences();mixedPrefs.primaryGoal = .aesthetic;mixedPrefs.minutes=90
mixedPrefs=CustomPlanner.frequency(mixedPrefs,lifts:6,cardio:3,gym:2,placement:.automatic)
let mixedPlan=CustomPlanner.build(mixedPrefs)
verify(mixedPrefs.liftingWeekdays.count==6 && mixedPrefs.cardioWeekdays.count==3,"six lifts plus three cardio")
verify(mixedPlan.days.filter{!$0.exercises.isEmpty && $0.cardio>0}.count==3,"combined days appear in workout player")
verify(mixedPlan.days.filter{$0.location=="Gym"}.count==2,"gym visit limit unchanged")
verify(mixedPlan.days.filter{$0.name=="Recovery"}.count==1,"one full recovery day")
let separate=CustomPlanner.frequency(mixedPrefs,lifts:4,cardio:2,gym:2,placement:.separate)
verify(separate.mixedCardioDays?.isEmpty==true && separate.schedule.values.filter{$0 == .cardio}.count==2,"separate preference")
let together=CustomPlanner.frequency(mixedPrefs,lifts:4,cardio:2,gym:2,placement:.together)
verify(together.mixedCardioDays?.count==2 && together.schedule.values.filter{$0 == .cardio}.isEmpty,"together preference")
let zero=CustomPlanner.frequency(mixedPrefs,lifts:6,cardio:0,gym:2,placement:.automatic)
verify(CustomPlanner.build(zero).days.allSatisfy{$0.cardio==0},"zero cardio respected even with endurance goal")
let auto=CustomPlanner.frequency(mixedPrefs,lifts:4,cardio:2,gym:2,placement:.automatic)
verify(CustomPlanner.schedulingOptions(auto).count>1,"AI has meaningful schedule choices")
var manual=auto;manual.cardioPlacement = .manual
verify(CustomPlanner.schedulingOptions(manual)==[manual],"manual schedule cannot be rearranged by AI")
let short=CustomPlanner.frequency(mixedPrefs,lifts:4,cardio:4,gym:2,placement:.together)
var shortPlan=short;shortPlan.minutes=30
let shortResult=CustomPlanner.build(shortPlan)
verify(shortResult.days.filter{!$0.exercises.isEmpty}.allSatisfy{$0.exercises.count<=3 && $0.cardio==10 && $0.minutes==30},"combined workout reserves time for cardio")
let mixedBytes=try JSONEncoder().encode(mixedPrefs)
verify(try! JSONDecoder().decode(TrainingPreferences.self,from:mixedBytes)==mixedPrefs,"mixed preferences persist")
var oldMixed=try JSONSerialization.jsonObject(with:mixedBytes) as! [String:Any];oldMixed.removeValue(forKey:"mixedCardioDays");oldMixed.removeValue(forKey:"cardioPlacement")
verify(try! JSONDecoder().decode(TrainingPreferences.self,from:JSONSerialization.data(withJSONObject:oldMixed)).mixedCardioDays==nil,"v1.2 preferences still decode")
verify(try! JSONDecoder().decode(PlanResult.self,from:JSONEncoder().encode(mixedPlan)).resolvedMixedCardioDays==mixedPrefs.mixedCardioDays,"chosen schedule persists")
for l in 0...6 { for c in 0...6 { for g in 0...l { for mode in [CardioPlacement.automatic,.together,.separate] {
    let p=CustomPlanner.frequency(mixedPrefs,lifts:l,cardio:c,gym:g,placement:mode)
    for option in CustomPlanner.schedulingOptions(p) {
        verify(option.liftingWeekdays.count==l && option.cardioWeekdays.count==c && option.schedule.values.filter{$0 == .gym}.count==g && option.schedule.values.filter{$0 != .rest}.count<=6,"all generated frequencies preserve counts and recovery")
    }
}}}}
print("14 mixed-cardio checks passed (including exhaustive frequency combinations)")

// v1.3 manual routine and sport conditioning checks
var athlete=TrainingPreferences();athlete.beginner=false;athlete.primaryGoal = .aesthetic;athlete.minutes=90
athlete.sports=[SportPractice(sport:.archery,days:[2],minutes:90,demanding:true)]
let sportsPlan=CustomPlanner.build(athlete)
verify(sportsPlan.days.first{$0.weekday==2}!.exercises.allSatisfy{$0.sets==2},"reduce volume on demanding practice day")
verify(sportsPlan.warnings.contains{$0.contains("Archery")},"sport-specific guidance included")
verify(athlete.sportContext.contains("90 min"),"duration available to AI")
verify(try! JSONDecoder().decode(TrainingPreferences.self,from:JSONEncoder().encode(athlete))==athlete,"sport preferences round trip")
let placed=CustomPlanner.frequency(athlete,lifts:4,cardio:1,gym:2,placement:.together)
verify(!placed.cardioWeekdays.contains(2),"avoid demanding practice when placing cardio")
var allSports=athlete;allSports.sports=[SportPractice(sport:.archery,days:Set(CustomPlanner.weekdays),minutes:60,demanding:true)]
verify(CustomPlanner.build(allSports).warnings.contains{$0.contains("No day free")},"sport load can remove rest day")
var draft=ManualRoutine.blank();verify(ManualRoutine.build(draft)==nil,"blank cannot be saved")
let custom=Plan.e("Custom cable row","Upper back",4,6,10,35,5,"stack lbs",120,["Control each rep"])
draft[0].name="My pull day";draft[0].location="Gym";draft[0].exercises=[custom,Plan.lateral];draft[0].cardio=25
let customPlan=ManualRoutine.build(draft)!
verify(customPlan.manual==true && customPlan.days[0].exercises==[custom,Plan.lateral] && customPlan.days[0].cardio==25,"manual exact order and prescription")
verify(customPlan.days[0].location=="Gym" && customPlan.days[0].name=="My pull day","manual title and location")
verify(ManualRoutine.library.contains{$0.name==Plan.lateral.name},"search library includes plan exercises")
verify(Set(ManualRoutine.library.map(\.name)).count==ManualRoutine.library.count,"library deduplicated")
var duplicate=draft;duplicate[0].exercises.append(custom);verify(ManualRoutine.build(duplicate)==nil,"duplicate exercises rejected to preserve logging keys")
var bad=draft;bad[0].exercises=[Plan.e("Bad","Other",3,15,5,10,5,"lbs",90,[])];verify(ManualRoutine.build(bad)==nil,"invalid rep range rejected")
let persisted=try JSONDecoder().decode(PlanResult.self,from:JSONEncoder().encode(customPlan));verify(persisted.manual==true && persisted.days==customPlan.days,"manual routine round trip")
verify(customPlan.days.map(ManualDay.init).map(\.plan)==customPlan.days,"manual plan can be edited again")
var previousData=AppData();previousData.logs=[ExerciseLog(exercise:custom.name,date:Date(),sets:[LiftSet(weight:35,reps:8,done:true)])];previousData.customPlan=customPlan
verify(try! JSONDecoder().decode(AppData.self,from:JSONEncoder().encode(previousData)).logs==previousData.logs,"workout history retained with manual plan")
print("16 manual routine and sport checks passed")

var profile=FitnessProfile();profile.age=30;profile.heightInches=66;profile.weightPounds=160;profile.sex = .male
verify(profile.valid,"valid profile")
let trial=profile.trial(Plan.lateral);verify(trial>0 && trial<=Plan.lateral.weight,"conservative trial")
profile.sex = .female;verify(profile.trial(Plan.lateral)==trial,"sex does not assume strength")
profile.weightPounds=90;verify(profile.trial(Plan.incline)<=FitnessProfile().trial(Plan.incline),"lighter trial heuristic")
profile.heightInches=999;verify(!profile.valid,"invalid profile rejected")
profile.heightInches=66;verify(try! JSONDecoder().decode(FitnessProfile.self,from:JSONEncoder().encode(profile))==profile,"profile round trip")
verify(Progression.choice(.suggested,exercise:Plan.lateral,previous:5,suggested:7.5)==7.5,"accept progression")
verify(Progression.choice(.smaller,exercise:Plan.lateral,previous:5,suggested:7.5)==6.25,"smaller progression")
verify(Progression.choice(.hold,exercise:Plan.lateral,previous:5,suggested:7.5)==5,"hold load")
verify(Progression.choice(.reduce,exercise:Plan.lateral,previous:5,suggested:7.5)==2.5,"reduce load")
verify(Progression.choice(.custom,exercise:Plan.lateral,previous:5,suggested:7.5,custom:6)==6,"custom load")
verify(Progression.choice(.custom,exercise:Plan.lateral,previous:5,suggested:7.5,custom:.nan)==5,"invalid custom load safe")
var sprinter=SportPractice(sport:.running);sprinter.trackEvents=[.hundred,.twoHundred]
var thrower=SportPractice(sport:.running);thrower.trackEvents=[.shot,.discus]
verify(sprinter.eventFocus.contains("calves") && !sprinter.eventFocus.contains("chest"),"sprint priorities")
verify(thrower.eventFocus.contains("chest") && thrower.eventFocus.contains("grip"),"throwing priorities")
verify(sprinter.conditioning != thrower.conditioning,"event-specific guidance")
verify(try! JSONDecoder().decode(SportPractice.self,from:JSONEncoder().encode(sprinter))==sprinter,"track event round trip")
let calves=WorkoutDiscovery.suggestions(focus:.calves,gear:[],avoid:[],limit:3);verify(!calves.isEmpty && calves.allSatisfy{$0.muscle=="Calves"},"bodyweight calf suggestions")
let abSuggestions=WorkoutDiscovery.suggestions(focus:.abs,gear:[.cables],avoid:[],limit:6);verify(abSuggestions.contains{$0.muscle=="Abs"},"abs suggestions")
verify(WorkoutDiscovery.suggestions(focus:.shoulders,gear:[],avoid:[],limit:5).isEmpty,"no unavailable shoulder equipment")
verify(WorkoutDiscovery.suggestions(focus:.calves,gear:[],avoid:Set(calves.map(\.name)),limit:3).isEmpty,"exercise exclusion in discovery")
let cycle=WorkoutDiscovery.day(kind:.cycling,focus:nil,gear:[],avoid:[],minutes:30,location:"Outdoors",weekday:2);verify(cycle.exercises.isEmpty && cycle.cardio==30,"timed cardio")
let yoga=WorkoutDiscovery.day(kind:.yoga,focus:nil,gear:[],avoid:[],minutes:30,location:"Home",weekday:2);verify(yoga.exercises.isEmpty && yoga.cardio==0,"non-aerobic timed activity")
let strengthSession=WorkoutDiscovery.day(kind:.strength,focus:.abs,gear:[.cables],avoid:[],minutes:30,location:"Gym",weekday:2);verify(!strengthSession.exercises.isEmpty && strengthSession.cardio==0,"targeted strength session")
var endurancePrefs=TrainingPreferences();endurancePrefs.primaryGoal = .endurance;verify(WorkoutDiscovery.recommended(endurancePrefs).first == .running,"goal workout suggestions")
var extraData=AppData();extraData.fitnessProfile=profile;extraData.startingLoads=[Plan.lateral.name:4];extraData.active=ActiveSession(day:2,date:Date(),sets:[:],snapshot:cycle,activity:.cycling,adHoc:true);extraData.sessions=[SessionLog(day:2,date:Date(),duration:1800,completed:0,total:0,cardio:30,activeCalories:125,activity:.cycling,adHoc:true)];let restored=try JSONDecoder().decode(AppData.self,from:JSONEncoder().encode(extraData));verify(restored.active?.snapshot==cycle && restored.active?.adHoc==true && restored.sessions[0].activeCalories==125 && restored.startingLoads?[Plan.lateral.name]==4,"ad hoc persistence and calories")
print("25 profile, progression, discovery and track checks passed")
verify(Set(Evidence.library.map(\.id)).count==Evidence.library.count,"unique research IDs")
verify(Evidence.library.allSatisfy{$0.url.scheme=="https" && !$0.limitation.isEmpty},"research URLs and limitations")
verify(Evidence.forExercise(Plan.lateral.name).contains{$0.id=="lateral"},"lateral raise evidence")
verify(Evidence.forExercise(Plan.tri.name).contains{$0.id=="triceps"},"triceps evidence")
verify(Evidence.forExercise(CustomPlanner.seatedCurl.name).contains{$0.id=="hamstrings"},"hamstring evidence")
verify(Evidence.forExercise(Plan.calf.name).contains{$0.id=="calves"},"calf evidence")
verify(Evidence.forPlan(mixedPlan.days).contains{$0.id=="cardio"},"combined plan evidence")
verify(Evidence.selected("made-up-study")==nil,"reject fabricated evidence ID")
verify(!Evidence.context(["lateral"]).contains("made-up-study") && Evidence.context(["lateral"]).contains("Limitation:"),"grounded context includes caveats")
print("9 evidence checks passed")
let full=Plan.days.first{!$0.exercises.isEmpty}!
let shortened=QuickPlan.shorten(full,minutes:30)
verify(shortened.minutes<=30 && shortened.exercises.count<=full.exercises.count,"shorten respects time and count")
verify(Set(shortened.exercises.map(\.id)).isSubset(of:Set(full.exercises.map(\.id))),"shorten preserves exercise selection")
let easier=QuickPlan.easier(full)
verify(zip(full.exercises,easier.exercises).allSatisfy{$0.sets >= $1.sets && $1.sets>=1},"easy workout volume")
verify(easier.cardio<=full.cardio,"easy cardio volume")
let options=QuickPlan.alternatives(Plan.lateral,gear:[.dumbbells],avoid:[],existing:[])
verify(!options.isEmpty && options.allSatisfy{$0.muscle==Plan.lateral.muscle},"equipment compatible swap")
verify(QuickPlan.alternatives(Plan.lateral,gear:[],avoid:[],existing:[]).isEmpty,"reject missing equipment")
verify(QuickPlan.alternatives(Plan.lateral,gear:[.dumbbells],avoid:Set(options.map(\.id)),existing:[]).isEmpty,"swap exclusions")
let moved=QuickPlan.reschedule(Plan.days,from:2,to:5)!
verify(moved.count==7 && moved.first{$0.weekday==2}?.name==Plan.days.first{$0.weekday==5}?.name,"weekday swap")
verify(QuickPlan.reschedule(Plan.days,from:2,to:2)==nil,"reject same-day swap")
verify(QuickPlan.replace(full,old:full.exercises[0],new:full.exercises[0])==nil,"reject duplicate swap")
let meal=Plan.meals[0];let totals=MealTotals.calculate(meals:[meal],logged:[meal.id],portions:[meal.id:2],extra:[ExtraFood(name:"Snack",calories:100,protein:8)])
verify(totals.calories==meal.calories*2+100 && totals.protein==meal.protein*2+8,"portion and extra food totals")
verify(MealTotals.calculate(meals:[meal],logged:[],portions:[meal.id:2],extra:[]).calories==0,"unlogged meals excluded")
let activeSets=Dictionary(uniqueKeysWithValues:full.exercises.map{($0.id,[LiftSet(weight:0,reps:10,done:true)])})
verify(QuickPlan.nextIndex(full,sets:activeSets)==full.exercises.count,"resume finished session")
var notDone=activeSets;notDone[full.exercises[0].id]![0].done=false
verify(QuickPlan.nextIndex(full,sets:notDone)==0,"resume incomplete exercise")
var ux=AppData();ux.savedRoutines=[SavedRoutine(name:"Test",plan:PlanResult(days:Plan.days,warnings:[],origin:"Test"),preferences:nil)];ux.dayOverrides=["today":shortened];ux.mealPortions=["today":[meal.id:2]];ux.extraFoods=["today":[ExtraFood(name:"Snack",calories:100,protein:8)]];ux.active=ActiveSession(day:2,date:Date(),sets:activeSets,restUntil:Date());ux.unitKG=true
let uxDecoded=try JSONDecoder().decode(AppData.self,from:JSONEncoder().encode(ux))
verify(uxDecoded.savedRoutines?.first?.name=="Test" && uxDecoded.dayOverrides?["today"]==shortened && uxDecoded.mealPortions?["today"]?[meal.id]==2 && uxDecoded.extraFoods?["today"]?.first?.protein==8 && uxDecoded.active?.restUntil != nil && uxDecoded.unitKG==true,"new features round trip")
print("15 experience checks passed")

verify(QuickPlan.nextIndex(full,sets:[:])==0,"missing set data is not complete")
print("1 additional resume regression check passed")

// v1.7 release logic regression checks
var fp17=FitnessProfile();fp17.age=25;fp17.heightInches=69;fp17.weightPounds=150;fp17.sex = .male
verify(NutritionEstimate.make(fp17,activity:1.55) != nil,"adult nutrition estimate")
verify(NutritionEstimate.make(fp17,activity:9)==nil,"reject unsupported activity factor")
fp17.age=18;verify(NutritionEstimate.make(fp17,activity:1.55)==nil,"outside source age range")
fp17.age=25;fp17.sex = .undisclosed;verify(NutritionEstimate.make(fp17,activity:1.55)==nil,"do not infer sex")
var food17=FoodPreferences();food17.vegan=true
let vegan17=MealPlanner.choose(prefs:food17,calories:2600,protein:120,day:2)!
verify(vegan17.count==5 && vegan17.allSatisfy(food17.permits),"vegan catalog plan")
verify(!food17.permits(Plan.meals[0]),"exclude eggs and milk")
verify(MealPlanner.validated(vegan17.map(\.id),prefs:food17)==vegan17,"validated AI meal plan")
verify(MealPlanner.validated(Plan.meals.prefix(5).map(\.id),prefs:food17)==nil,"reject incompatible AI meal")
verify(MealPlanner.validated(["Invented recipe"],prefs:food17)==nil,"reject invented AI meals")
food17.excluded="tofu, oats";verify(MealPlanner.choose(prefs:food17,calories:2600,protein:120,day:2)==nil,"no matching breakfast reports failure")
verify(FoodLookup.validBarcode("0123456789012") && !FoodLookup.validBarcode("abc123"),"barcode format validation")
verify(FoodLookup.food(name:"Yogurt",kcal:100,protein:10,grams:150)?.calories==150,"food portion calories")
verify(FoodLookup.food(name:"Yogurt",kcal:100,protein:10,grams:150)?.protein==15,"food portion protein")
verify(FoodLookup.food(name:"Yogurt",kcal:100,protein:10,grams:-1)==nil,"reject negative portion")
verify(FoodLookup.food(name:"Yogurt",kcal:.infinity,protein:10,grams:100)==nil,"reject nonfinite nutrient")
var data17=AppData();data17.gymInventories=[GymInventory(name:"Home gym",equipment:[.dumbbells])];data17.selectedGym=data17.gymInventories?.first?.id;data17.foodPreferences=food17;data17.mealPlans=["2026-12-02":vegan17.map(\.id)];data17.savedFoods=[ExtraFood(name:"Yogurt",calories:150,protein:15)]
let restored17=try BackupValidation.decode(JSONEncoder().encode(data17));verify(restored17.gymInventories==data17.gymInventories && restored17.mealPlans==data17.mealPlans && restored17.foodPreferences==food17,"backup restores v1.7 settings")
var invalid17=data17;invalid17.mealPlans=["2026-12-02":["Fake meal"]];verify((try? BackupValidation.decode(JSONEncoder().encode(invalid17)))==nil,"reject invalid backup recipes")
invalid17=data17;invalid17.mealPortions=["2026-12-02":["x":-20]];verify((try? BackupValidation.decode(JSONEncoder().encode(invalid17)))==nil,"reject unsafe portion backup")
verify((try? BackupValidation.decode(Data("not json".utf8)))==nil,"reject malformed backup")
verify(CoachRules.action("makeUpNewAction") == .unsupported,"unknown AI action rejected")
verify(CoachRules.focus("Abs & core") == .abs && CoachRules.focus("invented muscle")==nil,"validate muscle intent")
let p17=TrainingPreferences();let focus17=CoachRules.adjusted(p17,focus:.abs);verify(focus17.focusMuscles?.contains(.abs)==true && focus17.schedule==p17.schedule && focus17.home==p17.home,"focus adjustment preserves constraints")
var arch17=SportPractice(sport:.archery);let support17=SportSupport.workout(arch17,gear:[.dumbbells,.bench],avoid:[],weekday:2,location:"Home")
verify(support17 != nil && support17!.exercises.count<=4 && support17!.exercises.allSatisfy{$0.sets==2},"modest sport support session")
verify(Evidence.get("energy") != nil && Evidence.get("running") != nil,"new source IDs resolve")
print("24 release logic checks passed")

// v1.8 personal recipe tests
var r18=PersonalRecipe();r18.name="Family chili";r18.servings=4;r18.ingredients="1 lb beans\n2 cups tomatoes";r18.directions="Simmer until cooked.";r18.sourceText="Original recipe";r18.batchCalories=1600;r18.batchProtein=100
verify(r18.valid,"valid recipe")
let m18=r18.meal(in:"Dinner")!
verify(m18.calories==400 && m18.protein==25,"per serving batch division")
verify(r18.food(portions:1.5)?.calories==600 && r18.food(portions:1.5)?.protein==38,"fractional serving logging")
verify(m18.id != r18.meal(in:"Dinner")!.id,"meal assignment creates immutable snapshot identity")
verify(m18.ingredients.count==2 && m18.ingredients[0].contains("1/4"),"grocery batch serving context")
var incomplete18=r18;incomplete18.batchProtein=nil
verify(incomplete18.valid && incomplete18.meal(in:"Dinner")==nil && incomplete18.food(portions:1)==nil,"unknown nutrition not treated as zero")
incomplete18.batchProtein = -1;verify(!incomplete18.valid,"negative protein rejected")
incomplete18=r18;incomplete18.servings=0;verify(!incomplete18.valid,"invalid serving count")
verify(r18.food(portions:0)==nil && r18.meal(in:"Invalid slot")==nil,"invalid logging requests")
let base18=MealPlanner.choose(prefs:FoodPreferences(),calories:2600,protein:120,day:2)!
let merged18=RecipeRules.merged(base18,["Dinner":m18]);verify(merged18.count==5 && merged18.first{$0.slot=="Dinner"}==m18,"manual recipe replaces only selected slot")
verify(!RecipeRules.mayReplace(slot:"Dinner",meals:merged18,logged:[m18.id]) && RecipeRules.mayReplace(slot:"Lunch",meals:merged18,logged:[m18.id]),"logged recipe preserved")
var d18=AppData();d18.personalRecipes=[r18];d18.recipeSelections=["day":["Dinner":m18]];d18.meals=["day":[m18.id]]
let round18=try BackupValidation.decode(JSONEncoder().encode(d18));verify(round18.personalRecipes==d18.personalRecipes && round18.recipeSelections==d18.recipeSelections,"recipe backup round trip")
d18.personalRecipes=[];verify(d18.recipeSelections?["day"]?["Dinner"]==m18,"delete library recipe preserves historical meal")
d18.recipeSelections=["day":["Lunch":m18]];verify((try? BackupValidation.decode(JSONEncoder().encode(d18)))==nil,"mismatched meal slot rejected")
print("14 personal recipe checks passed")
let fixture19 = USDAFood(fdcId:42,description:"Test food",dataType:"Foundation",foodNutrients:[.init(nutrientId:1008,unitName:"KCAL",value:200),.init(nutrientId:1003,unitName:"G",value:20),.init(nutrientId:1005,unitName:"G",value:15),.init(nutrientId:1093,unitName:"MG",value:100),.init(nutrientId:1087,unitName:"G",value:2)])
verify(fixture19.nutrition.values["Calories"]==200 && fixture19.nutrition.values["Calcium"]==nil,"USDA units validated")
var ing19=RecipeIngredientMatch.parse("250 g chicken")
verify(ing19.grams==250 && ing19.query=="chicken","gram parsing")
verify(RecipeIngredientMatch.parse("2 cups rice").grams==nil,"volume not guessed")
verify(abs((RecipeIngredientMatch.parse("1 1/2 lb rice").grams ?? 0)-680.388555)<0.001,"mixed fraction mass")
ing19.selected=fixture19;verify(ing19.nutrients==nil,"unconfirmed record not counted");ing19.reviewed=true
verify(ing19.nutrients?.values["Calories"]==500,"grams scale nutrients")
let missing19=RecipeNutrients(values:["Calories":50,"Protein":4]);let total19=RecipeNutrients.total([ing19.nutrients!,missing19])!
verify(total19.values["Calories"]==550 && total19.values["Sodium"]==nil,"incomplete nutrient not zero")
var recipe19=PersonalRecipe();recipe19.name="Chicken dinner";recipe19.ingredients=ing19.line;recipe19.directions="Cook thoroughly";recipe19.servings=2;recipe19.analysis=RecipeAnalysis(ingredients:[ing19]);recipe19.batchCalories=500;recipe19.batchProtein=50
verify(recipe19.valid && recipe19.meal(in:"Dinner")?.nutrition?.values["Carbohydrates"]==18.75,"per serving macros")
verify(recipe19.food(portions:0.5)?.nutrition?.values["Sodium"]==62.5,"fractional portions scale macros")
var edited19=recipe19;edited19.ingredients="400 g chicken";verify(!edited19.valid && edited19.reviewedNutrients==nil,"ingredient edits invalidate analysis")
var changed19=recipe19;changed19.batchCalories=100;verify(!changed19.valid,"mismatched totals rejected")
verify(RecipeHealthGoal.recommended(.aesthetic) == .muscle && RecipeHealthGoal.recommended(.endurance) == .fuel && RecipeHealthGoal.recommended(.hybrid) == .hybrid,"goal mapped to recipe focus")
let variation19=RecipeHealth.draft(original:recipe19,goal:.muscle,title:"Chicken and beans",ingredients:["250 g chicken","100 g beans"],directions:"Cook chicken thoroughly, add beans.",servings:2,prefs:FoodPreferences())!
verify(variation19.id != recipe19.id && variation19.batchCalories==nil && variation19.analysis==nil && recipe19.batchCalories==500,"variation preserves original and clears nutrition")
var pref19=FoodPreferences();pref19.excluded="beans";verify(RecipeHealth.draft(original:recipe19,goal:.muscle,title:"Chicken and beans",ingredients:["250 g chicken","100 g beans"],directions:"Cook thoroughly",servings:2,prefs:pref19)==nil,"excluded ingredient rejected")
verify(RecipeHealth.draft(original:recipe19,goal:.muscle,title:"Same",ingredients:[ing19.line],directions:"Cook thoroughly",servings:2,prefs:FoodPreferences())==nil,"unchanged ingredients rejected")
var data19=AppData();data19.personalRecipes=[recipe19,variation19];let round19=try BackupValidation.decode(JSONEncoder().encode(data19));verify(round19.personalRecipes==data19.personalRecipes,"analysis and variation backup round trip")
print("16 recipe nutrition and tailoring checks passed")

// v2.0 handoff hardening
let t20=Date(timeIntervalSince1970:1800000000)
var d20=AppData();d20.active=ActiveSession(day:2,date:t20,sets:["lift":[LiftSet(weight:20,reps:10,done:true),LiftSet(weight:20,reps:10)]],cardio:12,snapshot:Plan.days.first,activity:.mixed)
let f20=SessionCommit.finish(d20,at:t20.addingTimeInterval(90),energy:123)!
verify(d20.active != nil && f20.active==nil && f20.logs.count==1 && f20.sessions.count==1,"atomic finish leaves original intact")
verify(f20.sessions[0].date==t20 && f20.sessions[0].duration==90 && f20.sessions[0].completed==1 && f20.sessions[0].total==2,"session retains start date and counts")
verify(f20.sessions[0].activeCalories==123 && f20.sessions[0].cardio==12,"session measurements preserved")
verify(SessionCommit.finish(f20,at:t20,energy:nil)==nil,"duplicate finish no-op")
verify(SessionCommit.finish(d20,at:t20,energy:-1)?.sessions[0].activeCalories==nil,"invalid energy absent")
let plateau20=(0..<3).map { i in ExerciseLog(exercise:"lift",date:t20.addingTimeInterval(Double(i)*86400),sets:[LiftSet(weight:20,reps:10,done:true)]) }
verify(TrainingInsight.plateau(plateau20,exercise:"lift"),"plateau on three comparable sessions")
verify(!TrainingInsight.plateau(Array(plateau20.prefix(2)),exercise:"lift"),"not enough observations")
var improving20=plateau20;improving20[2]=ExerciseLog(exercise:"lift",date:t20.addingTimeInterval(2*86400),sets:[LiftSet(weight:20,reps:11,done:true)])
verify(!TrainingInsight.plateau(improving20,exercise:"lift"),"rep increase not plateau")
var adjusted20=plateau20;adjusted20[2].excludeFromProgression=true
verify(!TrainingInsight.plateau(adjusted20,exercise:"lift"),"adjusted logs excluded")
var check20=CheckIn();check20.energy=1
verify(TrainingInsight.recovery(check20,recorded:t20,now:t20.addingTimeInterval(60)),"fresh check-in recovery suggestion")
verify(!TrainingInsight.recovery(check20,recorded:t20,now:t20.addingTimeInterval(90000)) && !TrainingInsight.recovery(check20,recorded:nil,now:t20),"stale or absent check-in ignored")
let meal20=recipe19.meal(in:"Dinner")!;let extra20=ExtraFood(name:"Unknown fiber",calories:200,protein:10)
let nutrients20=DailyNutrients.calculate(meals:[meal20],logged:[meal20.id],portions:[meal20.id:2],extra:[extra20])
verify(nutrients20["Calories"]?.known==700 && nutrients20["Protein"]?.known==60,"daily calories and protein include portions")
verify(nutrients20["Sodium"]?.known==250 && nutrients20["Sodium"]?.covered==1 && nutrients20["Sodium"]?.complete==false,"partial nutrient coverage")
verify(nutrients20["Fiber"]?.covered==0 && nutrients20["Fiber"]?.complete==false,"missing nutrients not presented as zero")
let chat20=CoachMemory.bounded((0..<45).map { _ in LocalCoachMessage(user:true,text:String(repeating:"x",count:4100),topic:"unknown") })
verify(chat20.count==40 && chat20.allSatisfy{$0.text.count==4000 && $0.topic==nil},"memory bounds and citation guard")
var remember20=AppData();remember20.rememberCoach=true;remember20.coachMessages=chat20;remember20.checkInDate=t20
let decoded20=try BackupValidation.decode(JSONEncoder().encode(remember20))
verify(decoded20.coachMessages?.count==40 && decoded20.checkInDate==t20,"memory and check-in backup round trip")
remember20.coachMessages?.append(LocalCoachMessage(user:true,text:"overflow"))
verify((try? BackupValidation.decode(JSONEncoder().encode(remember20)))==nil,"reject oversized chat backup")
print("17 handoff hardening checks passed")

try runIntegrityTests()
runCoachTests()
runPlannerTests()
runImportTests()
try runPersistenceTests()
try MainActor.assumeIsolated { try runStoreTests() }
MainActor.assumeIsolated { runEverydayTests() }
print("\(checksPassed) record-integrity and storage checks passed")
