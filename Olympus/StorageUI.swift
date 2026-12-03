import SwiftUI

/// Appears on Today only while records are not safely on this device. Otherwise it takes no space.
struct StorageNotice: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if let notice {
            Panel {
                Label(notice.title, systemImage: "exclamationmark.triangle.fill").font(.headline).foregroundStyle(.orange)
                Text(notice.detail).font(.subheadline).foregroundStyle(.secondary)
                if store.storage == .ready, store.unsaved {
                    Button("Try saving again", systemImage: "arrow.clockwise") { store.retrySave() }.frame(minHeight: 44)
                }
            }
            .accessibilityElement(children: .contain)
        }
    }
    private var notice: (title: String, detail: String)? {
        switch store.storage {
        case .waitingForUnlock:
            return ("Unlock to load your data", "Olympus cannot open your saved records until this iPhone has been unlocked once after restarting. Nothing has been changed or lost.")
        case .blocked:
            return ("Saving is off", "Your saved file is damaged and could not be copied aside, so Olympus will not write over it. Restore a backup under Coach to continue.")
        case .ready:
            return store.unsaved ? ("Changes not saved yet", "Your latest changes are in memory only. Free up storage and keep Olympus open; it will keep trying.") : nil
        }
    }
}

/// Export or remove damaged files that Olympus kept instead of overwriting, and delete all records.
struct StoragePanel: View {
    @EnvironmentObject var store: Store
    @State private var refresh = 0
    @State private var discard: URL?
    @State private var confirmErase = false
    @State private var status = ""
    var body: some View {
        let _ = refresh
        let files = store.local.preserved()
        Panel {
            Text("Stored on this iPhone").font(.headline)
            if !files.isEmpty {
                Text("Olympus kept these files because they could not be loaded. Export one to keep it or to send it for recovery. They contain personal records.").font(.caption).foregroundStyle(.secondary)
                ForEach(files, id: \.self) { file in
                    HStack {
                        ShareLink(item: file) { Label("Export \(file.lastPathComponent)", systemImage: "square.and.arrow.up").lineLimit(1).truncationMode(.middle) }
                        Spacer()
                        Button(role: .destructive) { discard = file } label: { Image(systemName: "trash").frame(minWidth: 44, minHeight: 44) }
                            .accessibilityLabel("Delete \(file.lastPathComponent)")
                    }
                }
            }
            Button("Delete all my data", systemImage: "trash", role: .destructive) { confirmErase = true }
                .frame(minHeight: 44).disabled(store.data.active != nil || store.storage != .ready)
            Text("Deletes every workout, meal, recipe, plan and setting stored by Olympus on this iPhone, including safety copies. Export a backup first if you may want them again. Workouts already saved to Apple Health are managed in the Health app.").font(.caption).foregroundStyle(.secondary)
            if !status.isEmpty { Text(status).font(.caption) }
        }
        .confirmationDialog("Delete this file?", isPresented: Binding(get: { discard != nil }, set: { if !$0 { discard = nil } }), titleVisibility: .visible) {
            Button("Delete file", role: .destructive) {
                if let file = discard { do { try store.local.discardPreserved(file) } catch { status = "That file could not be deleted." } }
                discard = nil; refresh += 1
            }
            Button("Cancel", role: .cancel) { discard = nil }
        }
        .confirmationDialog("Delete all Olympus data on this iPhone?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) { status = store.eraseEverything() ? "All Olympus data on this iPhone was deleted." : "Data could not be deleted right now."; refresh += 1 }
            Button("Cancel", role: .cancel) {}
        } message: { Text("This cannot be undone.") }
    }
}

/// Edits the saved profile through a draft, so a half-typed number is never written to disk.
/// The draft is saved each time it is complete and within range.
struct StoredFitnessProfilePanel: View {
    @EnvironmentObject var store: Store
    @State private var draft = FitnessProfile()
    @State private var loaded = false
    var body: some View {
        FitnessProfilePanel(profile: $draft)
            .onAppear { if !loaded { draft = store.data.fitnessProfile ?? FitnessProfile(); loaded = true } }
            .onChange(of: draft) { _, value in
                guard loaded, value.valid, value != (store.data.fitnessProfile ?? FitnessProfile()) else { return }
                var copy = store.data; copy.fitnessProfile = value; copy.trainingPreferences?.fitnessProfile = value; store.data = copy
            }
    }
}
