import SwiftUI

// The Train and Coach tabs, and the settings-style menu they share.
//
// Design rule for every tab: the thing a person came to do is at the top, one tap away.
// Everything else is a plain row in a short menu, as in the system Settings and Fitness apps.
// No slogans, no promotional cards, nothing expanded that the person did not open.

/// One row of a menu card: icon, title, optional detail line, chevron. At least 52 pt tall.
struct MenuRow: View {
    let title: String
    var detail: String? = nil
    let symbol: String
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.body.weight(.medium)).foregroundStyle(accent).frame(minWidth: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.primary)
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .frame(minHeight: 52).contentShape(Rectangle())
    }
}

/// A titled group of rows on one card. Put a `MenuDivider` between rows.
struct MenuCard<Content: View>: View {
    var title: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).font(.title3.bold()).padding(.horizontal, 4).accessibilityAddTraits(.isHeader) }
            VStack(spacing: 0) { content }
                .padding(.horizontal, 18).padding(.vertical, 6).frame(maxWidth: .infinity)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 25))
        }
    }
}

struct MenuDivider: View { var body: some View { Divider().padding(.leading, 42) } }

// MARK: - Train

struct Train: View {
    @EnvironmentObject var store: Store
    @Binding var player: Bool
    @State private var explore = false
    @State private var customize = false
    @State private var manual = false
    private var todayWeekday: Int { Calendar.current.component(.weekday, from: Date()) }

    var body: some View {
        Page {
            if let plan = store.data.customPlan {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.data.trainingPreferences?.goalTitle ?? "My program").font(.title2.bold())
                    Text(plan.origin).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                BuilderEntry()
            }
            MenuCard(title: store.data.customPlan == nil ? "Sample week" : "This week") {
                ForEach(Array(store.days.enumerated()), id: \.element.id) { index, day in
                    if index > 0 { MenuDivider() }
                    NavigationLink { DayDetail(day: day, player: $player) } label: { TrainDayRow(day: day, isToday: day.weekday == todayWeekday) }
                        .buttonStyle(.plain)
                }
            }
            MenuCard(title: "More") {
                Button { explore = true } label: { MenuRow(title: "Explore workouts", detail: "A one-off session. Your plan stays as it is.", symbol: "magnifyingglass") }.buttonStyle(.plain)
                if store.data.customPlan != nil {
                    MenuDivider()
                    Button { customize = true } label: { MenuRow(title: "Customize my program", symbol: "slider.horizontal.3") }.buttonStyle(.plain)
                    MenuDivider()
                    Button { manual = true } label: { MenuRow(title: "Build or edit my own routine", symbol: "square.and.pencil") }.buttonStyle(.plain)
                }
                MenuDivider()
                NavigationLink { RoutineLibrary() } label: { MenuRow(title: "Saved routines & reschedule", symbol: "bookmark") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { GymProfilesPage() } label: { MenuRow(title: "Gym equipment", symbol: "building.2") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { SportSupportPage(player: $player) } label: { MenuRow(title: "Sports conditioning", symbol: "sportscourt") }.buttonStyle(.plain)
            }
        }
        .navigationTitle("Train")
        .sheet(isPresented: $explore, onDismiss: { if store.data.active?.adHoc == true { player = true } }) { NavigationStack { WorkoutDiscoveryPage() } }
        .sheet(isPresented: $customize) { NavigationStack { PlanBuilder() } }
        .sheet(isPresented: $manual) { NavigationStack { ManualRoutineEditor() } }
    }
}

/// One day of the week on the Train tab. The whole row opens the day.
struct TrainDayRow: View {
    let day: DayPlan
    let isToday: Bool
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: day.symbol).font(.title3).foregroundStyle(day.minutes > 0 ? accent : Color.secondary).frame(minWidth: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(Calendar.current.weekdaySymbols[day.weekday - 1]).font(.caption).foregroundStyle(.secondary)
                    if isToday { Text("Today").font(.caption.weight(.semibold)).foregroundStyle(accent) }
                }
                Text(day.name).font(.headline).foregroundStyle(.primary)
                Text(day.minutes > 0 ? "\(day.location) · \(day.minutes) min" : "Rest day").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .padding(.vertical, 8).frame(minHeight: 60).contentShape(Rectangle())
    }
}

// MARK: - Coach

struct Coach: View {
    @EnvironmentObject var store: Store
    private var checkedInToday: Bool { store.data.checkInDate.map { Calendar.current.isDateInToday($0) } ?? false }

    var body: some View {
        Page {
            MenuCard(title: "Ask") {
                NavigationLink { CoachConversation() } label: { MenuRow(title: "Chat with Olympus", symbol: "bubble.left.and.bubble.right") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { ResearchCoach() } label: { MenuRow(title: "Ask the research coach", detail: "Answers from a reviewed library", symbol: "sparkles") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { ResearchLibrary(notes: Evidence.library) } label: { MenuRow(title: "Browse studies", symbol: "books.vertical") }.buttonStyle(.plain)
            }
            MenuCard(title: "Today") {
                NavigationLink { CheckInPage() } label: { MenuRow(title: "Daily check-in", detail: checkedInToday ? "Saved today" : "Sleep, energy and soreness", symbol: "heart.text.square") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { AdjustToday() } label: { MenuRow(title: "Adjust today’s workout", detail: store.data.active != nil ? "Finish your current workout first" : nil, symbol: "slider.horizontal.3") }
                    .buttonStyle(.plain).disabled(store.data.active != nil)
            }
            MenuCard(title: "You") {
                NavigationLink { ProfileProgramPage() } label: { MenuRow(title: "Profile & program", symbol: "person.crop.circle") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { TrainingPreferencesPage() } label: { MenuRow(title: "Training preferences", symbol: "dumbbell") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { NutritionTargetsPage() } label: { MenuRow(title: "Nutrition targets", detail: "\(store.data.profile.calories) kcal · \(store.data.profile.protein) g protein", symbol: "fork.knife") }.buttonStyle(.plain)
            }
            MenuCard(title: "Data") {
                NavigationLink { HealthSettingsPage() } label: { MenuRow(title: "Apple Health", detail: store.data.profile.health ? "On" : "Off", symbol: "heart") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { BackupRestorePage() } label: { MenuRow(title: "Units, backup & restore", symbol: "arrow.up.arrow.down.circle") }.buttonStyle(.plain)
                MenuDivider()
                NavigationLink { StoragePrivacyPage() } label: { MenuRow(title: "Storage & privacy", symbol: "lock") }.buttonStyle(.plain)
            }
        }
        .navigationTitle("Coach")
    }
}

struct CheckInPage: View {
    @EnvironmentObject var store: Store
    private var savedToday: Bool { store.data.checkInDate.map { Calendar.current.isDateInToday($0) } ?? false }
    private var advice: String {
        let c = store.data.profile.checkIn
        if c.sleep < 7 || c.energy <= 2 || c.soreness >= 4 { return "Consider an easier session, fewer sets, or recovery today. Do not force progression when tired or sore." }
        return "Your check-in suggests a normal session may be reasonable. Warm up and adjust according to how you feel."
    }
    var body: some View {
        Page {
            Panel {
                Stepper("Sleep: \(store.data.profile.checkIn.sleep.formatted()) hours", value: $store.data.profile.checkIn.sleep, in: 0...14, step: 0.5)
                Stepper("Energy: \(store.data.profile.checkIn.energy)/5", value: $store.data.profile.checkIn.energy, in: 1...5)
                Stepper("Soreness: \(store.data.profile.checkIn.soreness)/5", value: $store.data.profile.checkIn.soreness, in: 1...5)
            }
            Primary(title: savedToday ? "Saved for today" : "Save today’s check-in", symbol: "checkmark.circle") { store.data.checkInDate = Date() }
            Text(advice).font(.subheadline).foregroundStyle(.secondary)
            Text("Nothing in your program changes automatically.").font(.caption).foregroundStyle(.secondary)
        }
        .navigationTitle("Daily check-in").navigationBarTitleDisplayMode(.inline)
    }
}

struct ProfileProgramPage: View {
    @EnvironmentObject var store: Store
    @State private var customize = false
    @State private var manual = false
    var body: some View {
        Page {
            MenuCard(title: "Program") {
                Button { customize = true } label: { MenuRow(title: store.data.customPlan == nil ? "Build my program" : "Customize my program", detail: store.data.customPlan?.origin, symbol: "slider.horizontal.3") }.buttonStyle(.plain)
                MenuDivider()
                Button { manual = true } label: { MenuRow(title: "Build or edit my own routine", symbol: "square.and.pencil") }.buttonStyle(.plain)
            }
            StoredFitnessProfilePanel()
        }
        .navigationTitle("Profile & program").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $customize) { NavigationStack { PlanBuilder() } }
        .sheet(isPresented: $manual) { NavigationStack { ManualRoutineEditor() } }
    }
}

/// Choose the sports you play, from the Sports conditioning page.
struct SportsChoicePage: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Page {
            SportSelector(preferences: Binding(get: { store.data.trainingPreferences ?? TrainingPreferences() }, set: { store.data.trainingPreferences = $0 }))
            Text("Support sessions use these straight away. Your weekly program takes practice days into account the next time you customize it.").font(.caption).foregroundStyle(.secondary)
        }
        .navigationTitle("My sports").navigationBarTitleDisplayMode(.inline)
    }
}

struct TrainingPreferencesPage: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Page {
            Panel {
                Toggle("Spoken coaching", isOn: $store.data.profile.audio)
                Divider()
                Toggle("Beginner volume (2 sets)", isOn: $store.data.profile.beginner)
            }
            Text("Keep beginner volume until form and recovery are good. Working weights are test estimates, not prescribed strength levels.").font(.caption).foregroundStyle(.secondary)
        }
        .navigationTitle("Training preferences").navigationBarTitleDisplayMode(.inline)
    }
}

struct NutritionTargetsPage: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Page {
            Panel {
                Stepper("Energy: \(store.data.profile.calories) kcal", value: $store.data.profile.calories, in: 1800...5000, step: 100)
                Divider()
                Stepper("Protein: \(store.data.profile.protein) g", value: $store.data.profile.protein, in: 80...200, step: 5)
            }
            Text("These are flexible estimates, not limits. Use the meal planner on the Nutrition tab to choose new meals; portions stay editable.").font(.caption).foregroundStyle(.secondary)
        }
        .navigationTitle("Nutrition targets").navigationBarTitleDisplayMode(.inline)
    }
}

struct HealthSettingsPage: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var health: Health
    var body: some View {
        Page {
            Panel {
                Toggle("Use Apple Health", isOn: $store.data.profile.health).disabled(health.running)
                    .onChange(of: store.data.profile.health) { _, on in if on { Task { await health.authorize() } } else { health.disconnect() } }
                Text(health.status).font(.caption).foregroundStyle(.secondary)
            }
            if store.data.profile.health {
                Panel {
                    reading("Resting heart rate", health.resting.map { "\(Int($0)) bpm" })
                    Divider()
                    reading("HRV (SDNN)", health.hrv.map { "\(Int($0)) ms" })
                    Divider()
                    reading("VO₂ max (latest)", health.vo2.map { String(format: "%.1f", $0) })
                    Button("Refresh readings", systemImage: "arrow.clockwise") { health.refresh() }.frame(minHeight: 44)
                }
                Text("Readings may be old or unavailable, and are not medical measurements. Heart rate during an iPhone workout needs a compatible sensor. Change permissions in the Settings app.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Apple Health").navigationBarTitleDisplayMode(.inline)
    }
    private func reading(_ name: String, _ value: String?) -> some View {
        HStack { Text(name); Spacer(); Text(value ?? "No reading").foregroundStyle(value == nil ? .secondary : .primary) }
            .accessibilityElement(children: .combine)
    }
}

struct BackupRestorePage: View {
    var body: some View {
        Page { BackupPanel(); RestorePanel() }
            .navigationTitle("Units, backup & restore").navigationBarTitleDisplayMode(.inline)
    }
}

struct StoragePrivacyPage: View {
    var body: some View {
        Page {
            Panel {
                Text("Privacy & safety").font(.headline)
                Text("Core features work offline. Your logs are stored on this iPhone. Optional plan generation uses the on-device Apple Intelligence model; no health data is uploaded. Barcode lookup sends only the product code to Open Food Facts, and only when you ask for a lookup.").font(.subheadline).foregroundStyle(.secondary)
                Text("Seek professional evaluation for persistent pain or unrefreshing sleep, and stop any exercise that hurts.").font(.subheadline).foregroundStyle(.secondary)
            }
            StoragePanel()
        }
        .navigationTitle("Storage & privacy").navigationBarTitleDisplayMode(.inline)
    }
}
