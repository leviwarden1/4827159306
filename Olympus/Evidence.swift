import Foundation

struct ResearchNote: Identifiable, Hashable {
    let id: String
    let title: String
    let source: String
    let level: String
    let finding: String
    let limitation: String
    let url: URL
}

enum Evidence {
    static let reviewed = "2026-12-01"
    private static func note(_ id:String,_ title:String,_ source:String,_ level:String,_ finding:String,_ limitation:String,_ url:String)->ResearchNote {
        ResearchNote(id:id,title:title,source:source,level:level,finding:finding,limitation:limitation,url:URL(string:url)!)
    }
    static let library = [
        note("training","Resistance training and muscle growth","ACSM position stand · 2026","Overview of systematic reviews","Progressive resistance training improves strength and muscle size. Higher weekly volume (around 10 or more sets) can enhance hypertrophy; heavier loads favor maximal strength.","Healthy adult research. Ten sets is not a minimum for everyone; start with less when new, time-limited or recovering poorly. Exact set and rep prescriptions are coaching choices.","https://pubmed.ncbi.nlm.nih.gov/41843416/"),
        note("volume","Training load, sets and frequency","Currier et al. · British Journal of Sports Medicine · 2023","Systematic review and network meta-analysis","Many resistance-training prescriptions improve strength and hypertrophy. Multiple sets are useful; heavier loading particularly benefits strength.","No universal best program or exercise ranking. Equipment, preferences and consistency matter.","https://doi.org/10.1136/bjsports-2023-106807"),
        note("effort","Training effort and failure","Robinson et al. · Sports Medicine · 2024","Meta-regressions","Muscle growth tends to benefit from sets closer to failure, but the precise optimal proximity is uncertain. Strength does not require every set to reach failure.","Repetitions in reserve are estimates. The app's usual 2–3 reps in reserve and double-progression rule are conservative coaching implementations, not a proven unique optimum.","https://pubmed.ncbi.nlm.nih.gov/38970765/"),
        note("cardio","Combining strength and endurance","Schumann et al. · Sports Medicine · 2022","Systematic review and meta-analysis","Concurrent aerobic and strength training generally preserves hypertrophy and maximal strength gains. Explosive strength may be more sensitive to same-session training.","Sport-specific scheduling and individual fatigue matter. Separating harder sessions is a practical option, not a universal rule.","https://pubmed.ncbi.nlm.nih.gov/34757594/"),
        note("health","Aerobic activity for health","CDC · Adult Activity Guidelines","Public health guidance","Adults should work toward at least 150 minutes of moderate or 75 minutes of vigorous aerobic activity weekly, or an equivalent mix, plus strengthening on at least two days.","Build gradually. Not a mandatory starting workload; youth and clinical populations have different guidance.","https://www.cdc.gov/physical-activity-basics/guidelines/adults.html"),
        note("lateral","Cable versus dumbbell lateral raises","Larsen et al. · Frontiers in Physiology · 2025","Individual controlled study","Both methods produced similar lateral-deltoid growth under matched-range testing. Cable setup can change resistance near the bottom.","A single short study is not proof that one method always wins. Choose an available, comfortable variation.","https://pubmed.ncbi.nlm.nih.gov/40692697/"),
        note("triceps","Overhead triceps extensions","Maeo et al. · European Journal of Sport Science · 2023","Individual controlled study","Overhead cable elbow extensions produced greater triceps growth than neutral-arm cable extensions in this study.","Does not establish superiority over every triceps exercise; use another variation if overhead positioning is uncomfortable.","https://pubmed.ncbi.nlm.nih.gov/35819335/"),
        note("hamstrings","Seated versus prone leg curls","Maeo et al. · Medicine & Science in Sports & Exercise · 2021","Individual controlled study","Seated leg curls produced greater whole-hamstring hypertrophy than prone leg curls in the comparison.","Does not establish superiority over hip hinges or every alternative. Equipment and tolerance still govern choice.","https://pubmed.ncbi.nlm.nih.gov/33009197/"),
        note("calves","Standing versus seated calf raises","Maeo et al. · Physiological Reports · 2023","Individual controlled study","Knee-extended calf training produced greater gastrocnemius and overall calf growth than seated training in this comparison.","The study does not make every standing variation optimal. Use safe support and a comfortable range.","https://pubmed.ncbi.nlm.nih.gov/38156065/"),
        note("sex","Sex and relative muscle growth","2025 Bayesian meta-analysis · PeerJ","Systematic review and meta-analysis","Women and men have broadly similar potential for relative muscle growth following resistance training.","Absolute strength and individual needs vary. Do not infer starting strength or aesthetic preferences from sex.","https://pubmed.ncbi.nlm.nih.gov/40028215/"),
        note("abs","Abdominal training and visible abs","Vispute et al. · Journal of Strength and Conditioning Research · 2011","Individual controlled study","Abdominal exercise improved abdominal endurance but did not reduce abdominal fat in this study.","Visible abs depend on many factors. Do not promise targeted fat loss or require an extreme body-fat level.","https://pubmed.ncbi.nlm.nih.gov/21804427/"),
        note("protein","Protein and resistance training","Morton et al. · British Journal of Sports Medicine · 2018","Systematic review and meta-analysis","Protein supplementation can support resistance-training gains; the average estimated breakpoint for further lean-mass benefit was about 1.6 g/kg/day total protein.","Population average, not an exact individual requirement. Food is sufficient for many people. No automatic calorie deficit or individualized medical diet.","https://pubmed.ncbi.nlm.nih.gov/28698222/"),
        note("recomposition","Building muscle while losing fat","Barakat et al. · Strength and Conditioning Journal · 2020","Narrative review","Gaining muscle while losing fat has been reported in people who lift regularly as well as in beginners, most often alongside progressive resistance training and a higher protein intake.","A review of other studies, not a trial, and body-composition measurements carry error. The change is usually small and slower than gaining or losing alone, and is most likely in people who are new to training or returning to it. It does not set a calorie target: the reduction Olympus offers is a cautious starting point chosen by the app, not a research finding.","https://doi.org/10.1519/SSC.0000000000000584"),
        note("energy","Estimating resting energy expenditure","Mifflin et al. · American Journal of Clinical Nutrition · 1990","Prediction equation","An equation using age, height, weight and sex estimates resting energy expenditure in healthy adults.","The original sample was 19–78 years old. Individual energy needs and activity factors are uncertain. This is not a calorie prescription or weight-loss target.","https://pubmed.ncbi.nlm.nih.gov/2305711/"),
        note("running","Strength training for endurance athletes","Journal of Strength and Conditioning Research · 2025","Umbrella review","Strength training may improve endurance performance and running economy in middle- and long-distance endurance athletes.","Does not prescribe the ideal load for a given athlete. Coordinate with event practice, experience and recovery. Not a sprint or throwing technique study.","https://pubmed.ncbi.nlm.nih.gov/40153564/"),
        note("supplements","Exercise and athletic supplements","NIH Office of Dietary Supplements","Evidence-based reference","Creatine supports repeated high-intensity efforts in many adults. Protein powder can fill dietary gaps; caffeine has potential performance benefits and adverse effects. BCAAs have limited supporting evidence.","Supplements are optional. Follow adult screening, check medications and sport rules, and avoid unverified products or AI-generated doses.","https://ods.od.nih.gov/factsheets/ExerciseAndAthleticPerformance-HealthProfessional/")
    ]
    static func get(_ id:String)->ResearchNote? { library.first{$0.id==id} }
    static func forExercise(_ name:String)->[ResearchNote] {
        let n=name.lowercased();var ids=["training","effort"]
        if n.contains("lateral raise"){ids.insert("lateral",at:0)}
        if n.contains("overhead") && n.contains("triceps"){ids.insert("triceps",at:0)}
        if n.contains("seated leg curl"){ids.insert("hamstrings",at:0)}
        if n.contains("calf raise"){ids.insert("calves",at:0)}
        if n.contains("crunch"){ids.insert("abs",at:0)}
        return ids.compactMap(get)
    }
    static func forPlan(_ days:[DayPlan])->[ResearchNote] {
        var ids=Set(["training","volume","effort","sex"])
        if days.contains(where:{$0.cardio>0}) {ids.formUnion(["cardio","health"])}
        for e in days.flatMap(\.exercises) {ids.formUnion(forExercise(e.name).map(\.id))}
        return library.filter{ids.contains($0.id)}
    }
    static func planGuidance(_ days:[DayPlan], adult:Bool, beginner:Bool)->[String] {
        guard adult else {return ["The research library focuses on adults. Youth athletes need age-appropriate coaching; adult volume and supplement targets do not automatically apply."]}
        var messages:[String]=[]
        let strengthDays=days.filter{!$0.exercises.isEmpty}.count
        let aerobicMinutes=days.reduce(0){$0+$1.cardio}
        if strengthDays>0 && beginner {messages.append("Research-informed starting point: modest sets and controlled repetitions. Build volume gradually; ten weekly sets is not a beginner requirement.")}
        if aerobicMinutes>0 && aerobicMinutes<150 {messages.append("Planned cardio: \(aerobicMinutes) min/week. For adult health, build toward 150 moderate-intensity minutes (or equivalent vigorous activity), counting suitable activity outside the plan.")}
        return messages
    }
    static let planningRules = "Use the supplied verified evidence, not remembered or invented studies. Prefer stable, repeatable, tolerable exercises and balanced major-muscle coverage. Start with modest volume and progress based on performance. Do not equate EMG, continuous tension or aesthetics with proven superior growth. Prefer seated curls and overhead cable extensions if compatible; cable and dumbbell lateral raises are both valid. Do not require failure or forced increases. Adult evidence is not individualized youth or medical programming."
    static func context(_ ids:[String])->String {ids.compactMap(get).map{"[\($0.id)] \($0.finding) Limitation: \($0.limitation)"}.joined(separator:"\n")}
    // The model can route a question to a reviewed topic, but cannot author factual claims or source URLs.
    static func selected(_ id:String)->ResearchNote? {get(id)}
}
