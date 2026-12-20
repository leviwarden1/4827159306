import Foundation

struct GymInventory: Codable, Identifiable, Equatable {
    var id = UUID(); var name: String; var equipment: Set<Equipment>
}
struct FoodPreferences: Codable, Equatable {
    var vegetarian = false; var vegan = false; var excluded = ""; var economical = false
    var words: [String] { excluded.lowercased().split(separator:",").map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{ !$0.isEmpty } }
    func permits(_ m: Meal) -> Bool { conflicts(m).isEmpty }
    /// The person's own terms that this meal's name or ingredient text runs into; empty when none do.
    ///
    /// Matching is deliberately broad: a category such as "dairy", "gluten" or "nuts" also excludes the
    /// ingredients that normally contain it, and plurals match singulars. It reads recipe text only — it
    /// cannot see product labels or cross-contact, so it is a filter, never allergy protection.
    func conflicts(_ m: Meal) -> [String] { conflicts(name:m.name, ingredients:m.ingredients) }
    func conflicts(name: String, ingredients: [String]) -> [String] {
        let text = ([name]+ingredients).joined(separator:" ").lowercased()
        // Plant foods whose names contain a dairy word are not dairy.
        let dairyText = Self.plantNames.reduce(text) { $0.replacingOccurrences(of:$1,with:" ") }
        func hit(_ term:String) -> Bool { (Self.dairy.contains(term) ? dairyText : text).contains(term) }
        var found:[String] = []
        for word in words {
            let forms = Self.forms(word)
            let terms = forms + forms.flatMap { Self.categories[$0] ?? [] }
            if terms.contains(where:hit) { found.append(word) }
        }
        if (vegetarian || vegan), Self.meat.contains(where:hit) { found.append(vegan ? "vegan" : "vegetarian") }
        else if vegan, (Self.dairy + Self.otherAnimal).contains(where:hit) { found.append("vegan") }
        return found
    }
    static let meat = ["chicken","turkey","beef","pork","bacon","sausage","lamb","veal","steak","duck","meat","gelatin"] + fish + shellfish
    static let fish = ["fish","salmon","tuna","cod","tilapia","sardine","anchov","trout"]
    static let shellfish = ["shellfish","shrimp","prawn","crab","lobster","clam","mussel","oyster","scallop"]
    static let dairy = ["milk","yogurt","yoghurt","cheese","butter","cream","whey","casein","ghee","kefir"]
    static let otherAnimal = ["egg","honey","mayonnaise"]
    static let plantNames = ["peanut butter","almond butter","cashew butter","nut butter","seed butter","soy milk","almond milk","oat milk","coconut milk","rice milk","coconut cream","cream of tartar"]
    static let glutenGrains = ["wheat","bread","toast","tortilla","pita","pasta","noodle","flour","couscous","cracker","seitan","granola","barley","rye","oats"]
    static let nuts = ["nut","almond","cashew","pecan","pistachio","trail mix","granola"]
    /// Everyday category words mapped to the ingredient words that usually contain them.
    static let categories:[String:[String]] = [
        "dairy":dairy, "lactose":dairy, "milk":dairy,
        "gluten":glutenGrains, "wheat":glutenGrains.filter { !["barley","rye","oats"].contains($0) },
        "nut":nuts, "tree nut":nuts, "peanut":["peanut","trail mix","granola"],
        "fish":fish, "shellfish":shellfish, "seafood":fish+shellfish,
        "soy":["soy","tofu","edamame","tempeh","miso"], "egg":["egg","mayonnaise"],
        "sesame":["sesame","tahini","hummus"], "meat":meat, "pork":["pork","bacon","sausage"]
    ]
    /// A term plus its likely singular forms ("nuts" → "nut", "tomatoes" → "tomato", "berries" → "berry").
    static func forms(_ word:String) -> [String] {
        var out=[word]
        if word.count>4, word.hasSuffix("ies") { out.append(String(word.dropLast(3))+"y") }
        if word.count>4, word.hasSuffix("es") { out.append(String(word.dropLast(2))) }
        if word.count>3, word.hasSuffix("s") { out.append(String(word.dropLast())) }
        return out
    }
}
struct NutritionEstimate: Equatable {
    let calories: Int; let protein: Int
    // Adult screening; an estimate for discussion, not a prescription or a weight-loss algorithm.
    static func make(_ f:FitnessProfile, activity:Double) -> NutritionEstimate? {
        guard f.valid, let a=f.age, (19...78).contains(a), let w=f.weightPounds,let h=f.heightInches, let sex=f.sex, sex == .male || sex == .female, (1.2...1.9).contains(activity) else{return nil}
        let kg=w/2.2046226218; let cm=h*2.54; let bmi=kg/pow(cm/100,2)
        guard (18.5...40).contains(bmi) else{return nil}
        let resting=10*kg+6.25*cm-5*Double(a)+(sex == .male ? 5 : -161)
        let energy=Int((resting*activity/50).rounded())*50
        guard (1800...5000).contains(energy) else{return nil}
        return NutritionEstimate(calories:energy,protein:max(80,min(200,Int((kg*1.6/5).rounded())*5)))
    }

    /// The largest reduction Olympus will ever suggest, as a share of estimated maintenance.
    static let gentleReduction = 0.10
    /// Below this body-mass index no reduction is suggested at all.
    static let reductionFromBMI = 23.0
    /// A starting point for building muscle while losing fat, for the same screened adults as `make`.
    /// Protein is set higher (about 2 g per kg, within the app's limits). Energy is the maintenance estimate,
    /// reduced by a tenth only for someone who is not already lean, and never below the app's lower limit.
    /// It is a suggestion the person approves, not a prescription, and it is never applied automatically.
    static func recomposition(_ f:FitnessProfile, activity:Double) -> (targets:NutritionEstimate, maintenance:Int, reduced:Bool)? {
        guard let base=make(f,activity:activity), let w=f.weightPounds, let h=f.heightInches else{return nil}
        let kg=w/2.2046226218; let bmi=kg/pow(h*2.54/100,2)
        let protein=max(80,min(200,Int((kg*2.0/5).rounded())*5))
        guard bmi >= reductionFromBMI else{return (NutritionEstimate(calories:base.calories,protein:protein),base.calories,false)}
        let lower=max(1800,Int((Double(base.calories)*(1-gentleReduction)/50).rounded())*50)
        return (NutritionEstimate(calories:lower,protein:protein),base.calories,lower<base.calories)
    }
}
enum MealPlanner {
    static let extra:[Meal] = [
        .init(name:"Tofu breakfast scramble",slot:"Breakfast",calories:540,protein:29,ingredients:["6 oz firm tofu","2 slices whole grain bread","1 cup spinach","1 tbsp olive oil","1 orange"],method:"Crumble tofu into a pan with oil and spinach; cook through. Serve with toast and orange."),
        .init(name:"Oats & soy bowl",slot:"Breakfast",calories:550,protein:24,ingredients:["3/4 cup dry oats","1 cup soy beverage","1 banana","2 tbsp peanut butter"],method:"Simmer oats in soy beverage. Top with fruit and peanut butter."),
        .init(name:"Lentil rice bowl",slot:"Lunch",calories:650,protein:27,ingredients:["1 cup cooked lentils","1 cup cooked rice","1 cup broccoli","1 tbsp olive oil"],method:"Heat lentils and rice; add steamed broccoli and oil."),
        .init(name:"Chickpea wrap",slot:"Lunch",calories:620,protein:25,ingredients:["1 cup chickpeas","1 large tortilla","1/2 avocado","1 cup lettuce","1 tbsp tahini"],method:"Mash chickpeas and avocado; fill tortilla with lettuce and tahini."),
        .init(name:"Edamame & fruit",slot:"Snack",calories:290,protein:19,ingredients:["1 cup shelled edamame","1 apple"],method:"Cook edamame according to package directions. Serve with fruit."),
        .init(name:"Hummus & pita",slot:"Snack",calories:330,protein:12,ingredients:["1/2 cup hummus","1 whole wheat pita","1 carrot"],method:"Slice carrot and pita; serve with hummus."),
        .init(name:"Tofu stir fry",slot:"Dinner",calories:700,protein:34,ingredients:["8 oz firm tofu","1.5 cups cooked rice","1 cup mixed vegetables","1 tbsp olive oil"],method:"Cook tofu and vegetables in oil; serve with rice."),
        .init(name:"Bean chili & rice",slot:"Dinner",calories:660,protein:29,ingredients:["1.5 cups cooked beans","1 cup diced tomatoes","1 cup cooked rice","1 tsp olive oil"],method:"Simmer beans and tomatoes with seasoning; serve with rice."),
        .init(name:"Soy beverage & banana",slot:"Evening snack",calories:230,protein:9,ingredients:["1 cup soy beverage","1 banana"],method:"Serve together."),
        .init(name:"Roasted chickpeas",slot:"Evening snack",calories:240,protein:12,ingredients:["3/4 cup cooked chickpeas","1 tsp olive oil"],method:"Drain, dry and roast chickpeas with oil until crisp.")
    ]
    static var library:[Meal] {Plan.meals+extra}
    static func options(_ slot:String,_ prefs:FoodPreferences)->[Meal] {
        let meals=library.filter{$0.slot==slot && prefs.permits($0)}
        if prefs.economical{return meals.sorted{budgetScore($0)<budgetScore($1)}};return meals
    }
    private static func budgetScore(_ m:Meal)->Int {let s=m.name.lowercased();return s.contains("salmon") || s.contains("beef") ? 3 : s.contains("turkey") || s.contains("chicken") ? 2:1}
    static func validated(_ ids:[String],prefs:FoodPreferences)->[Meal]? {
        guard ids.count==Plan.slots.count,Set(ids).count==ids.count else{return nil}
        let result=ids.compactMap{id in library.first{$0.id==id && prefs.permits($0)}}
        guard result.count==ids.count,Set(result.map(\.slot))==Set(Plan.slots) else{return nil}
        return Plan.slots.compactMap{s in result.first{$0.slot==s}}
    }
    static func choose(prefs:FoodPreferences,calories:Int,protein:Int,day:Int)->[Meal]? {
        let groups=Plan.slots.map{options($0,prefs)};guard groups.allSatisfy({ !$0.isEmpty }) else{return nil}
        var best:[Meal]?;var bestScore=Double.infinity
        func visit(_ selected:[Meal],_ index:Int){if index==groups.count{let c=selected.reduce(0){$0+$1.calories};let p=selected.reduce(0){$0+$1.protein};let score=Double(abs(c-calories))+Double(max(0,protein-p))*7+Double(prefs.economical ? selected.reduce(0){$0+budgetScore($1)}*60:0);if score<bestScore{bestScore=score;best=selected};return};let g=groups[index];let start=((day%g.count)+g.count)%g.count;for i in 0..<g.count{visit(selected+[g[(start+i)%g.count]],index+1)}}
        visit([],0);return best
    }
}
struct FoodLookup: Codable {
    struct Product: Codable {let product_name:String?; let nutriments:[String:Double]?}
    // API responses may contain nonnumeric nutrient fields, so the UI extracts only exact numeric values from JSON.
    static func food(name:String,kcal:Double,protein:Double,grams:Double)->ExtraFood? {
        guard !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,kcal.isFinite,protein.isFinite,grams.isFinite,(0...1000).contains(kcal),(0...100).contains(protein),(1...2000).contains(grams),kcal*grams/100<=10000,protein*grams/100<=500 else{return nil}
        return ExtraFood(name:Limits.name(name),calories:Int((kcal*grams/100).rounded()),protein:Int((protein*grams/100).rounded()))
    }
    /// What a barcode lookup found, per 100 g. The reply comes from a community database and is untrusted:
    /// it is size-limited, only plain numbers in a plausible range are accepted, and the name is cut to length.
    /// Anything else is "not found", so the person enters the label by hand.
    static let maxReplyBytes = 2_000_000
    static func product(_ bytes: Data) -> (name: String, kcal: Double, protein: Double)? {
        guard bytes.count <= maxReplyBytes, let json = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              let product = json["product"] as? [String: Any], let n = product["nutriments"] as? [String: Any],
              let label = product["product_name"] as? String, !Limits.name(label).isEmpty,
              let kcal = number(n["energy-kcal_100g"]), let protein = number(n["proteins_100g"]),
              (0...1000).contains(kcal), (0...100).contains(protein) else { return nil }
        return (Limits.name(label), kcal, protein)
    }
    private static func number(_ value: Any?) -> Double? {
        guard let n = value as? NSNumber else { return nil } // a quoted number is text, and is not accepted
        let d = n.doubleValue; return d.isFinite ? d : nil
    }
    static func validBarcode(_ s:String)->Bool { [8,12,13,14].contains(s.count) && s.utf8.allSatisfy{(48...57).contains($0)} }

    // MARK: Search by name

    /// One search result, per 100 g. `serving` is the pack's stated serving in grams when it gives a usable one.
    struct Found: Identifiable, Equatable { let id: String; let name: String; let brand: String?; let kcal: Double; let protein: Double; let serving: Double? }
    static let maxResults = 25
    static let queryLength = 2...80

    /// The words to search for, or nil when there is nothing sensible to send.
    static func query(_ text: String) -> String? {
        let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        guard queryLength.contains(words.count), words.contains(where: { $0.isLetter || $0.isNumber }) else { return nil }
        return words
    }
    /// The request for a name search. Only the search words are sent; nothing about the person.
    static func searchURL(_ text: String) -> URL? {
        guard let words = query(text), var parts = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl") else { return nil }
        parts.queryItems = [("search_terms", words), ("search_simple", "1"), ("action", "process"), ("json", "1"), ("page_size", "30"), ("fields", "code,product_name,brands,serving_quantity,nutriments")].map { URLQueryItem(name: $0.0, value: $0.1) }
        return parts.url
    }
    /// Results of a name search. Untrusted, like a barcode reply: size-limited, at most `maxResults`, and an entry
    /// is kept only if it has a name and plain numbers in a plausible range. Nothing is guessed or filled in.
    static func search(_ bytes: Data) -> [Found] {
        guard bytes.count <= maxReplyBytes, let json = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any], let products = json["products"] as? [Any] else { return [] }
        var found: [Found] = [], seen = Set<String>()
        for (index, entry) in products.prefix(200).enumerated() {
            guard found.count < maxResults, let p = entry as? [String: Any], let label = p["product_name"] as? String, let n = p["nutriments"] as? [String: Any] else { continue }
            let name = Limits.name(label)
            guard !name.isEmpty, let kcal = number(n["energy-kcal_100g"]), let protein = number(n["proteins_100g"]), (0...1000).contains(kcal), (0...100).contains(protein) else { continue }
            let brand = (p["brands"] as? String).flatMap { $0.split(separator: ",").first }.map { String(Limits.name(String($0)).prefix(60)) }.flatMap { $0.isEmpty ? nil : $0 }
            let serving = number(p["serving_quantity"]).flatMap { (1...2000).contains($0) ? $0 : nil }
            let code = (p["code"] as? String).flatMap { validBarcode($0) ? $0 : nil } ?? "result-\(index)"
            guard seen.insert(code).inserted else { continue }
            found.append(Found(id: code, name: name, brand: brand, kcal: kcal, protein: protein, serving: serving))
        }
        return found
    }
}
enum BackupValidation {
    static let maxBytes = 25_000_000
    static func decode(_ bytes:Data)throws -> AppData {
        guard bytes.count<=maxBytes else{throw Failure.invalid}
        let d=try JSONDecoder().decode(AppData.self,from:bytes)
        try validate(d)
        return d
    }
    static func valid(_ d:AppData) -> Bool { (try? validate(d)) != nil }
    /// The single definition of records Olympus can load. Checked when reading a file and before writing one,
    /// so the app can never save something it would refuse to open.
    static func validate(_ d:AppData) throws {
        func validDay(_ day:DayPlan)->Bool {(1...7).contains(day.weekday) && (0...600).contains(day.minutes) && (0...240).contains(day.cardio) && day.exercises.count<=50 && Set(day.exercises.map(\.id)).count==day.exercises.count && day.exercises.allSatisfy(ManualRoutine.valid)}
        func validPlan(_ p:PlanResult)->Bool {p.days.count==7 && Set(p.days.map(\.weekday)).count==7 && p.days.allSatisfy(validDay)}
        guard d.customPlan.map(validPlan) ?? true,(d.savedRoutines ?? []).allSatisfy({validPlan($0.plan)}),(d.dayOverrides ?? [:]).values.allSatisfy(validDay),d.fitnessProfile?.valid ?? true,(1800...5000).contains(d.profile.calories),(80...200).contains(d.profile.protein),(d.mealPortions ?? [:]).values.flatMap({$0.values}).allSatisfy({$0.isFinite && (0.25...4).contains($0)}),(d.swaps.values).allSatisfy({(0...100000).contains($0)}),(d.extraFoods ?? [:]).values.flatMap({$0}).allSatisfy({(0...10000).contains($0.calories) && (0...500).contains($0.protein)}) else{throw Failure.invalid}
        guard (d.mealPlans ?? [:]).values.allSatisfy({ids in ids.count==Plan.slots.count && Set(ids).count==ids.count && Set(ids.compactMap{id in MealPlanner.library.first{$0.id==id}?.slot})==Set(Plan.slots)}), (d.startingLoads ?? [:]).values.allSatisfy({$0.isFinite && (0...100000).contains($0)}),(d.savedFoods ?? []).allSatisfy({(0...10000).contains($0.calories) && (0...500).contains($0.protein)}) else{throw Failure.invalid}
        guard (d.personalRecipes ?? []).allSatisfy(\.valid), Set((d.personalRecipes ?? []).map(\.id)).count == (d.personalRecipes ?? []).count, RecipeRules.validSelections(d.recipeSelections ?? [:]) else {throw Failure.invalid}
        guard (d.coachMessages ?? []).count <= 40, (d.coachMessages ?? []).allSatisfy({$0.text.count<=4000 && ($0.topic.map{Evidence.get($0) != nil} ?? true)}), (d.extraFoods ?? [:]).values.flatMap({$0}).allSatisfy({$0.nutrition?.valid ?? true}), (d.savedFoods ?? []).allSatisfy({$0.nutrition?.valid ?? true}), (d.recipeSelections ?? [:]).values.flatMap({$0.values}).allSatisfy({$0.nutrition?.valid ?? true}) else {throw Failure.invalid}
        guard MealLog.validSnapshots(d.mealSnapshots ?? [:]), d.logs.allSatisfy({ ($0.unit?.count ?? 0) <= 60 && ($0.key.map { !$0.isEmpty && $0.count <= 400 } ?? true) }) else {throw Failure.invalid}
        // Session summaries are totalled on the Progress tab; bound them so a crafted file cannot overflow.
        guard d.sessions.allSatisfy({ (0...Limits.maxSessionSeconds).contains($0.duration) && (0...100_000).contains($0.completed) && (0...100_000).contains($0.total) && (0...100_000).contains($0.cardio) && ($0.activeCalories.map { $0.isFinite && (0...Limits.maxEnergy).contains($0) } ?? true) }), (0...100_000).contains(d.active?.cardio ?? 0) else {throw Failure.invalid}
        guard BodyWeight.valid(d.bodyWeights ?? []), d.reminders.map(Reminders.valid) ?? true else {throw Failure.invalid}
        let sets=d.logs.flatMap(\.sets)+(d.active?.sets.values.flatMap{$0} ?? [])
        guard sets.allSatisfy({$0.weight.isFinite && (0...100000).contains($0.weight) && (0...600).contains($0.reps) && (0...5).contains($0.reserve)}),d.active?.snapshot.map(validDay) ?? true else{throw Failure.invalid}
    }
    enum Failure:Error {case invalid}
}
enum CoachAction: String, CaseIterable {case research, short, home, easy, rest, focus, unsupported}
enum CoachRules {
    static func action(_ s:String)->CoachAction {CoachAction(rawValue:s) ?? .unsupported}
    static func focus(_ name:String)->MuscleFocus? {MuscleFocus.allCases.first{$0.rawValue.caseInsensitiveCompare(name) == .orderedSame}}
    static func adjusted(_ p:TrainingPreferences, focus:MuscleFocus)->TrainingPreferences {var copy=p;copy.focusMuscles=(p.focusMuscles ?? []).union([focus]);return copy}
}

// Supplemental conditioning, not event technique or a replacement for a sport coach.
enum SportSupport {
    static func workout(_ sport:SportPractice, gear:Set<Equipment>, avoid:Set<String>, weekday:Int, location:String)->DayPlan? {
        let groups=sport.eventFocus.reduce(into:[String]()){if !$0.contains($1){$0.append($1)}}
        var exercises:[Exercise]=[];var used=avoid
        for group in groups {
            guard let candidate=CustomPlanner.catalog[group]?.first(where:{$0.required.isSubset(of:gear) && !used.contains($0.exercise.name)}) else{continue}
            let e=candidate.exercise;used.insert(e.name);exercises.append(Exercise(name:e.name,muscle:e.muscle,sets:2,low:e.low,high:e.high,weight:e.weight,increment:e.increment,unit:e.unit,rest:max(90,e.rest),cues:e.cues));if exercises.count==4{break}
        }
        guard !exercises.isEmpty else{return nil}
        return DayPlan(weekday:weekday,name:sport.sport.rawValue+" · Support · Easy",location:location,symbol:"sportscourt",minutes:30,exercises:exercises,cardio:0,note:"Supplemental strength only. Stop each set with 3–4 good reps left; coordinate with practice and competition. "+sport.conditioning)
    }
}
