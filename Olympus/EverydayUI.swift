import SwiftUI
import Charts
import Combine
import UserNotifications
import PhotosUI
import Vision

// Screens added in 2.4 to make the first ten minutes simpler: a welcome, a workout summary, shorter meal cards,
// one page for changing the plan, an optional body-weight log and reminders. Their rules are in Everyday.swift.

// MARK: - Welcome

/// The first thing a new person sees: what Olympus is, and one button. No prices, no sign-in.
struct WelcomeView: View {
    let start: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Image(systemName: "figure.strengthtraining.traditional").font(.system(size: 42, weight: .semibold)).foregroundStyle(accent)
                .frame(width: 84, height: 84).background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 24)).accessibilityHidden(true)
            Text("Welcome to Olympus").font(.largeTitle.bold())
            Text("Training and food, planned around your goal, your week and what you have to train with.").font(.title3).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 18) {
                point("clock", "A plan in about three minutes")
                point("hand.tap", "Log a set or a meal with one tap")
                point("lock", "Your records stay on this iPhone")
            }
            .padding(.vertical, 6)
            Primary(title: "Get started", symbol: "arrow.right", action: start)
        }
        .padding(.top, 12)
    }
    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(accent).frame(width: 32).accessibilityHidden(true)
            Text(text).font(.body)
        }
    }
}

// MARK: - Workout summary

/// Shown once, right after "Finish & save".
struct WorkoutSummaryView: View {
    let summary: WorkoutSummary
    let done: () -> Void
    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 52)).foregroundStyle(accent).accessibilityHidden(true)
                Text("Workout saved").font(.largeTitle.bold())
                Text(summary.name).font(.title3).foregroundStyle(.secondary)
            }
            MetricGrid {
                Metric(name: "Time", value: summary.duration, symbol: "clock")
                if summary.total > 0 { Metric(name: "Sets", value: "\(summary.completed) of \(summary.total)", symbol: "dumbbell") }
                if summary.cardio > 0 { Metric(name: "Cardio", value: "\(summary.cardio) min", symbol: "heart.fill", tint: .pink) }
                if let energy = summary.energy { Metric(name: "Active energy · sensor estimate", value: "\(Int(energy)) kcal", symbol: "flame.fill", tint: .orange) }
            }
            if !summary.bests.isEmpty {
                Panel {
                    Label(summary.bests.count == 1 ? "New personal best" : "New personal bests", systemImage: "trophy.fill").font(.headline).foregroundStyle(accent)
                    ForEach(summary.bests, id: \.self) { Text($0) }
                }
            }
            Primary(title: "Done", symbol: "checkmark", action: done)
        }
        .navigationTitle("Summary").navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Meals

/// One planned meal: its name, a clear Log button, and everything else (portions, swap) under "…".
struct MealCard: View {
    @EnvironmentObject var store: Store
    @Environment(\.dynamicTypeSize) private var textSize
    let meal: Meal
    let date: Date
    private var logged: Bool { store.data.meals[store.key(date), default: []].contains(meal.id) }
    private var portion: Double { store.portion(meal, date) }
    private var portions: [Double] { Array(Set([0.5, 0.75, 1, 1.25, 1.5, 2, 3, portion])).sorted() }
    private func words(_ p: Double) -> String { GroceryList.amount(p) + (p > 1.02 ? " portions" : " portion") }

    var body: some View {
        Panel {
            HStack {
                Eyebrow(text: meal.slot)
                Spacer()
                Menu {
                    Picker("Portions", selection: Binding(get: { portion }, set: { store.setPortion(meal, date, $0) })) {
                        ForEach(portions, id: \.self) { Text(words($0)).tag($0) }
                    }
                    Button("Swap for another meal", systemImage: "arrow.triangle.2.circlepath") { store.swap(meal, date) }.disabled(logged)
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title3).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Options for \(meal.name)")
            }
            if !logged, let notice = RecipeRules.exclusionNotice(for: meal, prefs: store.data.foodPreferences ?? FoodPreferences()) {
                Label(notice, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
            }
            // Side by side normally; stacked at the largest text sizes so neither the name nor the button is squeezed.
            let row = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            row {
                NavigationLink { MealDetail(meal: meal) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(meal.name).font(.headline).foregroundStyle(.primary).multilineTextAlignment(.leading)
                        Text("\(Int((Double(meal.calories) * portion).rounded())) kcal · \(Int((Double(meal.protein) * portion).rounded()))g protein" + (abs(portion - 1) > 0.01 ? " · " + words(portion) : "")).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button { store.toggleMeal(meal, date) } label: {
                    Label(logged ? "Logged" : "Log", systemImage: logged ? "checkmark" : "plus").font(.subheadline.weight(.semibold)).frame(minWidth: 72, minHeight: 44)
                }
                .buttonStyle(.bordered).tint(logged ? .secondary : accent)
                .accessibilityLabel(logged ? "Unlog \(meal.name)" : "Log \(meal.name)")
            }
        }
    }
}

// MARK: - Change my plan

/// Every way to change the weekly plan, in one place, each with a line saying what it is for.
struct ChangePlanPage: View {
    @EnvironmentObject var store: Store
    @State private var customize = false
    @State private var manual = false
    var body: some View {
        Page {
            MenuCard {
                Button { customize = true } label: { MenuRow(title: store.data.customPlan == nil ? "Build my program" : "Rebuild from my answers", detail: "Goal, days and equipment", symbol: "slider.horizontal.3") }.buttonStyle(.plain)
                MenuDivider()
                Button { manual = true } label: { MenuRow(title: "Edit exercises and days myself", detail: "Or paste a routine you already follow", symbol: "square.and.pencil") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { RoutineLibrary() } label: { MenuRow(title: "Saved routines", detail: "Keep this week, or move sessions to other days", symbol: "bookmark") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { GymProfilesPage() } label: { MenuRow(title: "Gym equipment", detail: "A list for each gym you use", symbol: "building.2") }.buttonStyle(.plain)
            }
            if let plan = store.data.customPlan { Text(PlanLabel.plain(plan.origin)).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4) }
        }
        .navigationTitle("Change my plan").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $customize) { NavigationStack { PlanBuilder() } }
        .sheet(isPresented: $manual) { NavigationStack { ManualRoutineEditor() } }
    }
}

// MARK: - Body weight

/// Optional. Olympus never asks for a reading, sets no target from one and makes no comment on one.
struct BodyWeightPanel: View {
    @EnvironmentObject var store: Store
    @State private var adding = false
    @State private var text = ""
    @State private var problem = false
    @State private var removing: WeightEntry?
    private var kg: Bool { store.data.unitKG == true }

    var body: some View {
        let entries = store.data.bodyWeights ?? []
        Panel {
            Text("Body weight").font(.title2.bold())
            if let last = entries.last {
                HStack(alignment: .firstTextBaseline) {
                    Text(BodyWeight.text(last.pounds, kg: kg)).font(.title.bold().monospacedDigit())
                    Spacer()
                    Text(last.date.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                if entries.count > 1 {
                    Chart {
                        ForEach(entries) { e in
                            LineMark(x: .value("Date", e.date), y: .value("Weight", kg ? e.pounds / BodyWeight.perKG : e.pounds))
                            PointMark(x: .value("Date", e.date), y: .value("Weight", kg ? e.pounds / BodyWeight.perKG : e.pounds))
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false)).frame(height: 160)
                    .accessibilityLabel("Body weight over time, \(entries.count) readings")
                }
            } else {
                Text("Optional. Add a reading whenever you like. Olympus never asks for one and sets no targets from it.").foregroundStyle(.secondary)
            }
            if adding {
                HStack(spacing: 10) {
                    TextField(kg ? "Weight in kg" : "Weight in lb", text: $text).keyboardType(.decimalPad).textFieldStyle(.roundedBorder)
                    Button("Save") { save() }.buttonStyle(.borderedProminent).tint(accent).disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                    Button("Cancel") { adding = false; problem = false }
                }
                if problem { Text("Enter a weight between \(BodyWeight.text(BodyWeight.pounds.lowerBound, kg: kg)) and \(BodyWeight.text(BodyWeight.pounds.upperBound, kg: kg)).").font(.caption).foregroundStyle(.orange) }
            } else {
                Button { adding = true; text = ""; problem = false } label: {
                    Label(entries.isEmpty ? "Add a reading" : "Add today’s reading", systemImage: "plus").frame(minHeight: 44).contentShape(Rectangle())
                }
            }
            if !entries.isEmpty {
                DisclosureGroup("All readings") {
                    ForEach(Array(entries.reversed().prefix(60))) { e in
                        HStack {
                            Text(e.date.formatted(date: .abbreviated, time: .omitted))
                            Spacer()
                            Text(BodyWeight.text(e.pounds, kg: kg)).monospacedDigit().foregroundStyle(.secondary)
                            Button { removing = e } label: { Image(systemName: "trash").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
                                .buttonStyle(.plain).foregroundStyle(.red)
                                .accessibilityLabel("Delete the reading from \(e.date.formatted(date: .abbreviated, time: .omitted))")
                        }
                    }
                }
            }
        }
        .confirmationDialog("Delete this reading?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button("Delete reading", role: .destructive) { if let r = removing { store.removeWeight(r.id) }; removing = nil }
            Button("Keep it", role: .cancel) { removing = nil }
        }
    }

    private func save() {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), store.logWeight(value) else { problem = true; return }
        adding = false; problem = false; text = ""
    }
}

// MARK: - Reminders

/// Schedules local notifications on this iPhone. Nothing here contacts a server.
@MainActor final class Notifier: ObservableObject {
    static let shared = Notifier()
    @Published private(set) var denied = false
    private var watching: AnyCancellable?
    private var workouts: [ReminderRequest]?
    private var restAt: Date?
    private var center: UNUserNotificationCenter { .current() }

    /// Follow the records for the life of the app, so reminders always match the saved plan and the running rest.
    func connect(_ store: Store) {
        guard watching == nil else { return }
        watching = store.$data.sink { [weak self] data in self?.apply(data) }
    }

    func refreshStatus() async { denied = await center.notificationSettings().authorizationStatus == .denied }

    /// Asked only when the person turns a reminder on.
    func allow() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        await refreshStatus()
        return granted
    }

    func apply(_ data: AppData) {
        // Reminders follow a saved program only; the sample week never sends any.
        let wanted = Reminders.workouts(days: data.customPlan?.days ?? [], settings: data.reminders)
        if wanted != workouts {
            workouts = wanted
            center.removePendingNotificationRequests(withIdentifiers: (1...7).map { Reminders.workoutPrefix + String($0) })
            for r in wanted {
                let content = UNMutableNotificationContent(); content.title = r.title; content.body = r.body; content.sound = .default
                var when = DateComponents(); when.weekday = r.weekday; when.hour = r.hour; when.minute = r.minute
                center.add(UNNotificationRequest(identifier: r.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true)))
            }
        }
        let next = data.active.flatMap { a in a.snapshot?.exercises.first { e in a.sets[e.id]?.contains(where: { !$0.done }) == true }?.name }
        let rest = Reminders.rest(until: data.active?.restUntil, next: next, settings: data.reminders, now: Date())
        if rest?.date != restAt {
            restAt = rest?.date
            center.removePendingNotificationRequests(withIdentifiers: [Reminders.restID])
            if let rest {
                let content = UNMutableNotificationContent(); content.title = rest.title; content.body = rest.body; content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, rest.date.timeIntervalSinceNow), repeats: false)
                center.add(UNNotificationRequest(identifier: Reminders.restID, content: content, trigger: trigger))
            }
        }
    }
}

struct RemindersPage: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var notifier = Notifier.shared
    private var settings: ReminderSettings { store.data.reminders ?? ReminderSettings() }
    private func change(_ edit: (inout ReminderSettings) -> Void) { var s = settings; edit(&s); store.data.reminders = s }
    private var time: Binding<Date> {
        Binding(get: { Calendar.current.date(from: DateComponents(hour: settings.hour, minute: settings.minute)) ?? Date() },
                set: { new in let c = Calendar.current.dateComponents([.hour, .minute], from: new); change { $0.hour = c.hour ?? 17; $0.minute = c.minute ?? 30 } })
    }

    var body: some View {
        Page {
            Panel {
                Toggle("Tell me when rest is over", isOn: Binding(get: { settings.restAlerts }, set: { on in
                    if on { Task { if await notifier.allow() { change { $0.restAlerts = true } } } } else { change { $0.restAlerts = false } }
                }))
                Text("A notification when your rest ends, for when the iPhone is locked or you are in another app.").font(.caption).foregroundStyle(.secondary)
                Divider()
                Toggle("Remind me on training days", isOn: Binding(get: { settings.workoutReminders }, set: { on in
                    if on { Task { if await notifier.allow() { change { $0.workoutReminders = true } } } } else { change { $0.workoutReminders = false } }
                }))
                if settings.workoutReminders { DatePicker("Time", selection: time, displayedComponents: .hourAndMinute) }
                Text(store.data.customPlan == nil ? "Reminders start once you have built a program." : "One reminder on each day with a session planned. Nothing on rest days.").font(.caption).foregroundStyle(.secondary)
            }
            if notifier.denied {
                Panel {
                    Label("Notifications are off for Olympus", systemImage: "bell.slash").font(.headline)
                    Text("Turn them on in Settings to use reminders.").font(.subheadline).foregroundStyle(.secondary)
                    Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
                        .frame(minHeight: 44)
                }
            }
            Text("Reminders are created on this iPhone. Nothing is sent anywhere.").font(.caption).foregroundStyle(.secondary)
        }
        .navigationTitle("Reminders").navigationBarTitleDisplayMode(.inline)
        .task { await notifier.refreshStatus() }
    }
}

// MARK: - Everyday movement

/// Steps today beside the other Apple Health tiles. Shown only when Apple Health is on.
struct StepsTile: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var health: Health
    var body: some View {
        let days = DebugOptions.demoSteps ?? health.stepDays
        if store.data.profile.health || DebugOptions.demoSteps != nil {
            let s = Movement.summary(days, now: Date(), calendar: .current)
            Metric(name: s.week.map { "Steps today · \($0.formatted()) a day this week" } ?? "Steps today", value: s.today.map { $0.formatted() } ?? "—", symbol: "figure.walk", tint: .green)
        }
    }
}

/// A calm note when this week is clearly below the person's own usual. At most once a week, and easy to dismiss.
struct MovementNote: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var health: Health
    var body: some View {
        let s = Movement.summary(DebugOptions.demoSteps ?? health.stepDays, now: Date(), calendar: .current)
        if store.data.profile.health || DebugOptions.demoSteps != nil, Movement.showNote(s, dismissed: store.data.movementNoteDismissed, now: Date()), let text = Movement.note(s) {
            Panel {
                Label("You’ve moved less than usual this week", systemImage: "figure.walk").font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
                Button { store.data.movementNoteDismissed = Date() } label: { Text("Got it").frame(minHeight: 44).contentShape(Rectangle()) }
            }
        }
    }
}

// MARK: - Food search by name

/// Search a public food database by name. Only the search words are sent. A result fills the form below it,
/// where the person checks the numbers and the amount before anything is logged.
struct FoodSearchPanel: View {
    let pick: (FoodLookup.Found) -> Void
    @State private var text = ""
    @State private var results: [FoodLookup.Found] = []
    @State private var loading = false
    @State private var message = ""
    @State private var photo: PhotosPickerItem?
    @State private var camera = false
    @State private var looks: [String] = []
    @State private var photoNote = ""

    var body: some View {
        Panel {
            Text("Find a food").font(.title2.bold())
            TextField("Search by name, such as Greek yogurt", text: $text).textInputAutocapitalization(.never).submitLabel(.search).onSubmit { Task { await search() } }
            Primary(title: loading ? "Searching…" : "Search", symbol: "magnifyingglass") { Task { await search() } }.disabled(loading || FoodLookup.query(text) == nil)
            Divider()
            Text("Or use a photo of your meal").font(.headline)
            HStack(spacing: 18) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) { Button { camera = true } label: { Label("Take a photo", systemImage: "camera").frame(minHeight: 44).contentShape(Rectangle()) } }
                PhotosPicker(selection: $photo, matching: .images) { Label("Choose a photo", systemImage: "photo").frame(minHeight: 44).contentShape(Rectangle()) }
            }
            if !looks.isEmpty {
                Text("Looks like").font(.caption).foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) { ForEach(looks, id: \.self) { name in Button { text = name; Task { await search() } } label: { Text(name.prefix(1).uppercased() + name.dropFirst()).frame(minHeight: 44) }.buttonStyle(.bordered).tint(accent) } }
                }
            }
            if !photoNote.isEmpty { Text(photoNote).font(.caption).foregroundStyle(.secondary) }
            Text("The photo is looked at on this iPhone and is not saved or sent. It can suggest what the food is, not how much is on the plate, so you always set the amount.").font(.caption).foregroundStyle(.secondary)
            if !message.isEmpty { Text(message).font(.caption).foregroundStyle(.secondary) }
            ForEach(results) { food in
                Divider()
                Button { pick(food) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(food.name).foregroundStyle(.primary).multilineTextAlignment(.leading)
                            Text((food.brand.map { $0 + " · " } ?? "") + "\(Int(food.kcal.rounded())) kcal · \(food.protein.formatted(.number.precision(.fractionLength(0...1)))) g protein per 100 g").font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
                    }
                    .frame(minHeight: 52).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Text("Sends only your search words to Open Food Facts. Entries are added by the public and can be wrong or incomplete, so check the numbers against the pack.").font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: photo) { _, item in Task { await look(try? await item?.loadTransferable(type: Data.self)) } }
        .fullScreenCover(isPresented: $camera) { CameraCapture { bytes in camera = false; Task { await look(bytes) } }.ignoresSafeArea() }
    }

    /// Ask the iPhone's own image classifier what is in the photo. Nothing is uploaded and the photo is not kept.
    @MainActor private func look(_ bytes: Data?) async {
        guard let bytes else { return }
        looks = []; photoNote = "Looking at the photo…"
        let seen = await Task.detached { () -> [(String, Double)]? in
            let request = VNClassifyImageRequest()
            do { try VNImageRequestHandler(data: bytes, options: [:]).perform([request]); return (request.results ?? []).map { ($0.identifier, Double($0.confidence)) } } catch { return nil }
        }.value
        guard let seen else { photoNote = "This photo could not be read on this iPhone. Type the food’s name instead."; return }
        looks = MealPhoto.suggestions(seen.map { (label: $0.0, confidence: $0.1) })
        photoNote = looks.isEmpty ? "Olympus could not tell what this is. Type the food’s name instead." : "Tap what it is, then choose the closest match and set how much you ate."
    }

    @MainActor private func search() async {
        guard !loading, let url = FoodLookup.searchURL(text) else { return }
        loading = true; message = ""; results = []
        defer { loading = false }
        do {
            var request = URLRequest(url: url)
            request.setValue("OlympusFitness/2.5", forHTTPHeaderField: "User-Agent"); request.timeoutInterval = 20
            let (bytes, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { message = "The food database is not answering. Try again, or enter the values yourself below."; return }
            results = FoodLookup.search(bytes)
            message = results.isEmpty ? "Nothing with usable nutrition was found. Try other words, or enter the values yourself below." : "Choose one, then check the numbers and the amount before logging."
        } catch { message = "Search is unavailable. Enter the values yourself below." }
    }
}

/// The system camera, for one photo. The picture is handed back as data and is not written anywhere.
struct CameraCapture: UIViewControllerRepresentable {
    let done: (Data?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController(); picker.sourceType = .camera; picker.delegate = context.coordinator; return picker
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (Data?) -> Void
        init(done: @escaping (Data?) -> Void) { self.done = done }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { done((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.8)) }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}

// MARK: - Build muscle, lose fat

/// A food starting point for the "Build muscle, lose fat" goal. Shown only for that goal, worked out only when asked,
/// and used only when the person taps to use it.
struct RecompositionTargets: View {
    @EnvironmentObject var store: Store
    @State private var activity = 1.55
    @State private var asked = false
    var body: some View {
        let found = asked ? NutritionEstimate.recomposition(store.data.fitnessProfile ?? FitnessProfile(), activity: activity) : nil
        Panel {
            Text("For building muscle and losing fat").font(.title3.bold())
            Text("Training does most of the work. Enough protein helps you keep and build muscle, and eating a little under what you burn lets fat come down slowly.").font(.subheadline).foregroundStyle(.secondary)
            Picker("Typical activity", selection: $activity) { Text("Light").tag(1.375); Text("Moderate").tag(1.55); Text("Very active").tag(1.725) }
            Button { asked = true } label: { Text("Work out a starting point").frame(minHeight: 44).contentShape(Rectangle()) }
            if asked {
                if let found {
                    Text("\(found.targets.calories) kcal · \(found.targets.protein) g protein").font(.title3.bold())
                    Text(found.reduced ? "About a tenth below your estimated \(found.maintenance) kcal. Olympus never suggests a bigger cut than that." : "The same as your estimated needs. At your current weight, training and protein are the levers, not eating less.").font(.caption).foregroundStyle(.secondary)
                    Primary(title: "Use these targets", symbol: "checkmark") { store.data.profile.calories = found.targets.calories; store.data.profile.protein = found.targets.protein }
                        .disabled(store.data.profile.calories == found.targets.calories && store.data.profile.protein == found.targets.protein)
                } else {
                    Text("This needs an adult profile (age 19 to 78) with age, height, weight and sex, under Coach, Profile & program. Some people need individual advice instead of an estimate.").font(.caption).foregroundStyle(.secondary)
                }
            }
            NavigationLink("What the research says") { ResearchLibrary(notes: ["recomposition", "protein", "energy"].compactMap { Evidence.get($0) }) }
            Text("An estimate to start from, not medical or dietary advice. If you feel weak, unwell or preoccupied with food, eat more and talk to a doctor or dietitian.").font(.caption).foregroundStyle(.secondary)
        }
    }
}
