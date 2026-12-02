import Foundation

/// User-reviewed recipe. Nutrition is optional until the user supplies batch totals.
struct PersonalRecipe: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var slot = "Dinner"
    var servings = 4
    var ingredients = ""
    var directions = ""
    var sourceText = ""
    var batchCalories: Double?
    var batchProtein: Double?
    var analysis: RecipeAnalysis?
    var reviewedNutrients: RecipeNutrients? { guard let analysis,analysis.matches(ingredientLines),let n=analysis.totals,n.values["Calories"]==batchCalories,n.values["Protein"]==batchProtein else{return nil};return n }
    var valid: Bool {
        (analysis.map{$0.matches(ingredientLines) && $0.totals?.values["Calories"] != nil && $0.totals?.values["Protein"] != nil && $0.totals?.values["Calories"] == batchCalories && $0.totals?.values["Protein"] == batchProtein} ?? true) && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 200 && Plan.slots.contains(slot) && (1...100).contains(servings) && ingredients.count <= 20000 && ingredientLines.count <= 1000 && directions.count <= 30000 && sourceText.count <= 50000 && (batchCalories.map { $0.isFinite && (0...10000*Double(servings)).contains($0) } ?? true) && (batchProtein.map { $0.isFinite && (0...500*Double(servings)).contains($0) } ?? true)
    }
    var ingredientLines: [String] { ingredients.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty } }
    func meal(in slot: String) -> Meal? {
        guard valid, Plan.slots.contains(slot), let c=batchCalories, let p=batchProtein, !ingredientLines.isEmpty else {return nil}
        let c1=Int((c/Double(servings)).rounded()), p1=Int((p/Double(servings)).rounded())
        return Meal(name:name,slot:slot,calories:c1,protein:p1,ingredients:ingredientLines.map { servings == 1 ? $0 : "\($0) (batch of \(servings); use 1/\(servings) per serving)" },method:directions,customID:"personal-\(id.uuidString)-\(UUID().uuidString)",nutrition:reviewedNutrients?.scaled(1/Double(servings)))
    }
    func food(portions: Double) -> ExtraFood? {
        guard valid, portions.isFinite, (0.25...4).contains(portions), let c=batchCalories, let p=batchProtein else{return nil}
        let kcal=(c/Double(servings)*portions).rounded(), protein=(p/Double(servings)*portions).rounded()
        guard kcal<=10000,protein<=500 else{return nil}
        return ExtraFood(name:"\(name) · \(portions.formatted()) serving(s)",calories:Int(kcal),protein:Int(protein),nutrition:reviewedNutrients.map{$0.scaled(portions/Double(servings))}.flatMap{$0.valid ? $0:nil})
    }
}
/// What happened when a person asked to put one of their own recipes into a day's plan.
enum RecipeAssignment: Equatable {
    case added
    /// The slot already holds a logged meal; history is not replaced.
    case slotLogged
    /// The recipe has no ingredients or reviewed nutrition yet.
    case notReady
    /// The recipe's text runs into these exclusions. Nothing was changed; ask the person, then confirm.
    case needsConfirmation([String])
}
extension PersonalRecipe {
    /// The person's exclusions that this recipe's name or ingredient list runs into.
    /// Reads the text only, like every dietary filter here: it is a prompt to check, never allergy protection.
    func conflicts(_ prefs: FoodPreferences) -> [String] { prefs.conflicts(name:name, ingredients:ingredientLines) }
}
enum RecipeRules {
    /// Decides whether a personal recipe may go into a slot. A recipe that conflicts with the person's
    /// exclusions is only added after they have seen the conflict and confirmed.
    static func assignment(_ recipe: PersonalRecipe, slot: String, meals: [Meal], logged: Set<String>, prefs: FoodPreferences, confirmed: Bool) -> (result: RecipeAssignment, meal: Meal?) {
        guard mayReplace(slot:slot, meals:meals, logged:logged) else { return (.slotLogged, nil) }
        guard let meal = recipe.meal(in:slot) else { return (.notReady, nil) }
        let found = recipe.conflicts(prefs)
        if !found.isEmpty && !confirmed { return (.needsConfirmation(found), nil) }
        return (.added, meal)
    }
    /// Plain wording for a conflict; nil when there is none.
    static func exclusionNotice(_ terms: [String]) -> String? {
        var seen = Set<String>(); let unique = terms.filter { seen.insert($0).inserted }
        guard !unique.isEmpty else { return nil }
        let diets = unique.filter { $0 == "vegan" || $0 == "vegetarian" }, words = unique.filter { $0 != "vegan" && $0 != "vegetarian" }
        var parts: [String] = []
        if !words.isEmpty {
            let list = words.count == 1 ? words[0] : words.dropLast().joined(separator: ", ") + " and " + words[words.count - 1]
            parts.append("mentions \(list), which you chose to avoid")
        }
        if let diet = diets.first { parts.append("does not look \(diet)") }
        return "This recipe " + parts.joined(separator: ", and ") + ". Check the ingredients before you eat it."
    }
    /// Notice for a meal already in a day's plan. Only a person's own recipes can conflict; built-in meals are filtered out instead.
    static func exclusionNotice(for meal: Meal, prefs: FoodPreferences) -> String? { meal.customID == nil ? nil : exclusionNotice(prefs.conflicts(meal)) }
    static func validSelections(_ all: [String:[String:Meal]]) -> Bool {
        all.values.allSatisfy { day in day.allSatisfy { slot, meal in Plan.slots.contains(slot) && slot == meal.slot && (meal.customID?.hasPrefix("personal-") == true) && !meal.name.isEmpty && meal.name.count<=200 && (0...10000).contains(meal.calories) && (0...500).contains(meal.protein) && meal.ingredients.count<=1000 && meal.ingredients.joined().count<=100000 && meal.method.count<=30000 } }
    }
    static func merged(_ base:[Meal], _ selections:[String:Meal]) -> [Meal] { Plan.slots.compactMap { slot in selections[slot] ?? base.first { $0.slot == slot } } }
    static func mayReplace(slot:String, meals:[Meal], logged:Set<String>) -> Bool { Plan.slots.contains(slot) && !meals.contains { $0.slot == slot && logged.contains($0.id) } }
}

// v1.9: per-100-g USDA search nutrients; absent values remain absent.
struct RecipeNutrients: Codable, Hashable {
    var values: [String:Double] = [:]
    static let keys = ["Calories","Protein","Carbohydrates","Fat","Fiber","Total sugars","Added sugars","Saturated fat","Sodium","Calcium","Iron","Potassium","Vitamin D","Vitamin C"]
    static func unit(_ key:String)->String {key == "Calories" ? "kcal" : key == "Vitamin D" ? "µg" : ["Sodium","Calcium","Iron","Potassium","Vitamin C"].contains(key) ? "mg" : "g"}
    var valid:Bool {values.keys.allSatisfy{Self.keys.contains($0)} && values.values.allSatisfy{$0.isFinite && $0>=0 && $0<=1_000_000}}
    func scaled(_ factor:Double)->Self {Self(values:values.mapValues{$0*factor})}
    static func total(_ items:[Self])->Self? {
        guard !items.isEmpty,items.allSatisfy(\.valid) else{return nil}
        var result:[String:Double]=[:]
        for k in keys where items.allSatisfy({$0.values[k] != nil}) {result[k]=items.reduce(0){$0+($1.values[k] ?? 0)}}
        let n=Self(values:result);return n.valid ? n:nil
    }
}
struct USDAFood: Codable, Hashable, Identifiable {
    let fdcId:Int;let description:String;let dataType:String?;let foodNutrients:[Nutrient]
    var id:Int {fdcId}
    struct Nutrient: Codable, Hashable {let nutrientId:Int?;let unitName:String?;let value:Double?}
    var nutrition:RecipeNutrients {
        let ids:[Int:String]=[1008:"Calories",1003:"Protein",1005:"Carbohydrates",1004:"Fat",1079:"Fiber",2000:"Total sugars",1235:"Added sugars",1258:"Saturated fat",1093:"Sodium",1087:"Calcium",1089:"Iron",1092:"Potassium",1114:"Vitamin D",1162:"Vitamin C"]
        var values:[String:Double]=[:]
        for n in foodNutrients {guard let id=n.nutrientId,let key=ids[id],let v=n.value,v.isFinite,v>=0,v<=100000,let unit=n.unitName?.lowercased() else{continue};let expected=RecipeNutrients.unit(key).lowercased();guard unit==expected || (expected=="µg" && ["ug","mcg","µg"].contains(unit)) else{continue};values[key]=v}
        return RecipeNutrients(values:values)
    }
}
struct USDAResults: Codable {let foods:[USDAFood]}
struct RecipeIngredientMatch: Codable, Hashable, Identifiable {
    var id=UUID();var line:String;var query:String;var grams:Double?;var selected:USDAFood?;var reviewed=false
    var nutrients:RecipeNutrients? {guard reviewed,let grams,grams.isFinite,(0.001...100000).contains(grams),let selected,selected.nutrition.values["Calories"] != nil,selected.nutrition.values["Protein"] != nil else{return nil};return selected.nutrition.scaled(grams/100)}
    static func parse(_ line:String)->Self {
        var cleaned=line.trimmingCharacters(in:.whitespacesAndNewlines)
        for (symbol,replacement) in [("½"," 1/2"),("¼"," 1/4"),("¾"," 3/4"),("⅓"," 1/3"),("⅔"," 2/3"),("⅛"," 1/8")] {cleaned=cleaned.replacingOccurrences(of:symbol,with:replacement)}
        let pattern = #"^\s*(\d+(?:\.\d+)?(?:\s+\d+/\d+|/\d+)?)[\s]*(kg|kilograms?|g|grams?|mg|milligrams?|oz|ounces?|lb|lbs|pounds?|cups?|tbsp|tablespoons?|tsp|teaspoons?)\b\s*(?:of\s+)?(.+)$"#
        if let regex=try? NSRegularExpression(pattern:pattern,options:.caseInsensitive),let m=regex.firstMatch(in:cleaned,range:NSRange(cleaned.startIndex...,in:cleaned)),let a=Range(m.range(at:1),in:cleaned),let u=Range(m.range(at:2),in:cleaned),let q=Range(m.range(at:3),in:cleaned) {
            let amount=cleaned[a].split(separator:" ").compactMap{part->Double? in let f=part.split(separator:"/");if f.count==2,let x=Double(f[0]),let y=Double(f[1]),y>0{return x/y};return Double(part)}.reduce(0,+)
            let unit=cleaned[u].lowercased();let multiplier:Double? = unit.hasPrefix("kg") || unit.hasPrefix("kilo") ? 1000 : unit.hasPrefix("mg") || unit.hasPrefix("milli") ? 0.001 : unit=="g" || unit.hasPrefix("gram") ? 1 : unit=="oz" || unit.hasPrefix("ounce") ? 28.349523125 : unit.hasPrefix("lb") || unit.hasPrefix("pound") ? 453.59237 : nil
            guard let first=multiplier.map({amount*$0}) else{return Self(line:line,query:Self.tidy(String(cleaned[q])),grams:nil)}
            // A second, smaller weight directly after the first is part of the same amount: "1 lb 4 oz", "1 kg 200 g".
            let rest=Self.tidy(String(cleaned[q]))
            if rest.first?.isNumber == true {
                let more=parse(rest)
                if let extra=more.grams,extra<first,more.query != rest {return Self(line:line,query:more.query,grams:first+extra)}
                // A number follows that is not a weight ("2 lb 3 large onions"): too ambiguous to prefill.
            }
            return Self(line:line,query:rest,grams:first)
        }
        let query=cleaned.replacingOccurrences(of:#"^\s*\d+(?:\.\d+)?\s+"#,with:"",options:.regularExpression)
        return Self(line:line,query:tidy(query),grams:nil)
    }
    /// Search text without the punctuation an amount leaves behind ("lb. beef" → "beef").
    static func tidy(_ text:String)->String {
        var t=Substring(text)
        while let c=t.first,c == "." || c == "," || c == ";" || c == ":" || c == "-" || c.isWhitespace {t=t.dropFirst()}
        if t.lowercased().hasPrefix("of ") {t=t.dropFirst(3)}
        return t.trimmingCharacters(in:.whitespacesAndNewlines)
    }
    /// Says which weight the chosen database entry expects. A recipe usually lists raw weights, and a cooked
    /// entry used with a raw weight (or the reverse) can be wrong by a factor of two or three for grains,
    /// pasta, legumes and meat. Nil when the entry does not say, or says both ("dry roasted").
    var weightNote:String? {
        guard let name=selected?.description.lowercased() else{return nil}
        let words=Set(name.split(whereSeparator:{!$0.isLetter}).map(String.init))
        let cooked = !words.isDisjoint(with:["cooked","boiled","roasted","baked","grilled","fried","braised","steamed","broiled","stewed","simmered","microwaved","prepared"])
        let raw = !words.isDisjoint(with:["raw","uncooked","dry","dried","unprepared"])
        if cooked && !raw {return "This entry is for the food after cooking. Enter its cooked weight, or choose a raw entry if you weighed it raw."}
        if raw && !cooked {return "This entry is for the raw or dry food. Enter its weight before cooking."}
        return nil
    }
}
struct RecipeAnalysis: Codable, Hashable {
    let ingredients:[RecipeIngredientMatch]
    var totals:RecipeNutrients? {let n=ingredients.compactMap(\.nutrients);guard n.count==ingredients.count else{return nil};return RecipeNutrients.total(n)}
    func matches(_ lines:[String])->Bool {ingredients.map(\.line)==lines && ingredients.count<=1000}
}
enum RecipeHealthGoal:String,CaseIterable,Identifiable {
    case balanced="Balanced nutrition",protein="More protein",fiber="More fiber",heart="Heart health",fuel="Training fuel",muscle="Muscle building",hybrid="Muscle & endurance",budget="Budget friendly"
    var id:String{rawValue}
    static func recommended(_ primary:PrimaryGoal?)->Self {switch primary {case .aesthetic,.muscle,.strength,.recomposition:return .muscle;case .hybrid:return .hybrid;case .endurance:return .fuel;default:return .balanced}}
    var guidance:String {switch self {
        case .muscle:return "Support muscle development with sufficient energy and protein, retaining carbohydrates for training. Do not restrict calories to reveal abs."
        case .hybrid:return "Include enough carbohydrates, energy and protein for combined lifting and endurance."
        case .fuel:return "Prioritize adequate energy and carbohydrate availability, plus protein for recovery."
        case .protein:return "Increase protein using suitable ingredients while maintaining enough overall energy."
        case .fiber:return "Increase fiber gradually using whole grains, legumes, fruits or vegetables as tolerated."
        case .heart:return "Favor unsaturated fats, plant foods and lower-sodium options when appropriate."
        case .budget:return "Use affordable staples, frozen produce or beans where appropriate; do not claim exact prices."
        case .balanced:return "Use varied ingredients and adequate energy; do not assume fewer calories means healthier."
    }}
}
struct RecipeSwap:Identifiable,Hashable {var id:String{title};let title:String;let detail:String}
enum RecipeHealth {
    static let source="https://www.heart.org/en/healthy-living/healthy-eating/cooking-skills/cooking/smart-substitutions-to-eat-healthy/"
    static func suggestions(_ r:PersonalRecipe,goal:RecipeHealthGoal)->[RecipeSwap] {
        let text=r.ingredients.lowercased();var ideas:[RecipeSwap]=[]
        func add(_ title:String,_ detail:String){ideas.append(RecipeSwap(title:title,detail:detail))}
        if text.contains("butter") && !text.contains("peanut butter") {add("Try an unsaturated cooking oil","For sautéing or roasting, consider olive or canola oil instead of butter. Baking needs recipe-specific adjustments.")}
        if ["white rice","white flour","all-purpose flour","all purpose flour","white bread"].contains(where:text.contains) {add("Try a whole-grain alternative","Replace some refined grain with a whole-grain option for fiber; adjust liquid and cooking time.")}
        if ["bacon","sausage","fatty beef"].contains(where:text.contains){add("Consider a less salty or leaner protein","Try a suitable lean protein or beans. Check the label and adjust seasoning.")}
        if ["sour cream","mayonnaise"].contains(where:text.contains){add("Try plain Greek yogurt","Where texture permits, use plain yogurt instead of some sour cream or mayonnaise for a protein-rich alternative. Contains milk.")}
        if text.contains("sugar") || text.contains("syrup"){add("Adjust added sweetness to taste","If the recipe allows, try a modest reduction in added sugar. Baking texture may change; keep enough energy for training.")}
        if [.protein,.muscle,.hybrid].contains(goal) {add("Add a protein-rich side or ingredient","Consider a compatible food such as beans, tofu, eggs, dairy or lean meat based on your dietary needs. Recalculate with the actual amount.")}
        if goal == .fiber || goal == .balanced || goal == .heart {add("Add plant variety","Consider vegetables, fruit, legumes or whole grains that fit the recipe and your dietary restrictions.")}
        if goal == .heart {add("Review sodium","Compare labels and try no-salt-added options or herbs and spices where appropriate.")}
        if [.fuel,.hybrid,.muscle].contains(goal) {add("Fuel your workout","Include sufficient carbohydrate, protein and fluid for your session. A lower-calorie version is not necessarily better.")}
        if goal == .budget {add("Use affordable staples","Try frozen vegetables, beans, oats or other local staples where appropriate. Compare unit prices.")}
        return ideas
    }
    static let athleticSource="https://pubmed.ncbi.nlm.nih.gov/26920240/"
    static func draft(original:PersonalRecipe, goal:RecipeHealthGoal, title:String, ingredients:[String], directions:String, servings:Int, prefs:FoodPreferences)->PersonalRecipe? {
        let clean=ingredients.map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty}
        guard !clean.isEmpty,clean.count<=1000,!directions.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,(1...100).contains(servings) else{return nil}
        let joined=clean.joined(separator:"\n")
        guard joined != original.ingredients else{return nil}
        var r=PersonalRecipe();r.name=String((title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? original.name+" · "+goal.rawValue:title).prefix(200));r.slot=original.slot;r.servings=servings;r.ingredients=joined;r.directions=directions
        let text=Meal(name:r.name,slot:r.slot,calories:0,protein:0,ingredients:clean,method:r.directions)
        guard r.valid,prefs.permits(text),!prefs.words.contains(where:{r.directions.lowercased().contains($0)}) else{return nil}
        return r // New ID; never carry forward original nutrition, analysis or logs.
    }
}
