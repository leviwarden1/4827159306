import SwiftUI

/// Paste a routine as text, see what was read, then hand the draft to the routine editor for review.
struct RoutineImportPage: View {
    let use: ([ManualDay]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    private var result: RoutineImport.Result { RoutineImport.parse(text) }
    private var found: [ManualDay] { result.days.filter { !$0.exercises.isEmpty || $0.cardio > 0 } }

    var body: some View {
        Form {
            Section {
                TextEditor(text: $text).frame(minHeight: 180).accessibilityLabel("Routine text")
            } header: { Text("Your routine") } footer: {
                Text("One exercise per line, such as “Bench press 3x8 @ 135 lb”. Start each day with its name, such as “Monday” or “Day 1”.")
            }
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Section("What Olympus read") {
                    if found.isEmpty { Text("No exercises found yet.").foregroundStyle(.secondary) }
                    ForEach(found) { day in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Calendar.current.weekdaySymbols[day.weekday - 1] + " · " + day.name).font(.headline)
                            ForEach(day.exercises) { e in Text(e.name + " · " + e.target + (e.weight > 0 ? " · \(e.weight.formatted()) \(e.unit)" : "")).font(.subheadline).foregroundStyle(.secondary) }
                            if day.cardio > 0 { Text("\(day.cardio) min cardio").font(.subheadline).foregroundStyle(.secondary) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if !result.skipped.isEmpty {
                    Section {
                        ForEach(Array(result.skipped.enumerated()), id: \.offset) { _, line in Text(line).font(.subheadline) }
                    } header: { Text("Not understood") } footer: { Text("These lines were left out. You can add them by hand in the next step.") }
                }
            }
        }
        .navigationTitle("Paste a routine").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Use") { use(result.days); dismiss() }.disabled(found.isEmpty) }
        }
    }
}
