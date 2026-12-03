import Foundation

/// The on-device JSON file that holds all Olympus records, plus the safety copies beside it.
///
/// Foundation-only so the same code runs in the portable test suite. Rules:
/// - "The file is missing" and "the file could not be read" are different. Only a missing file means a
///   fresh start; a file that cannot be read right now (for example while the phone is still locked) is
///   never replaced.
/// - A file that reads but does not validate is copied aside before anything else is written.
/// - Each launch keeps a copy of the last file that loaded correctly, so one bad write cannot take the
///   whole history with it.
struct LocalFile {
    let url: URL
    var folder: URL { url.deletingLastPathComponent() }
    /// The file as it was at the start of the most recent successful launch.
    var previous: URL { folder.appendingPathComponent("local.previous.json") }
    static let preservedPrefix = "local-unreadable-"

    static var standard: LocalFile {
        LocalFile(url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Olympus/local.json"))
    }

    enum Loaded {
        /// No records exist yet.
        case empty
        case ok(AppData)
        /// The main file was damaged or missing; the copy from the previous launch was loaded instead.
        case restoredPrevious(AppData, preserved: String?)
        /// The main file was damaged and no earlier copy was usable. The damaged file was kept under this name.
        case unreadable(preserved: String)
        /// The file exists but cannot be opened at the moment. Try again later; do not write.
        case unavailable
        /// The file is damaged and could not be copied aside. Writing would destroy it, so writing is off.
        case blocked
    }

    /// Owner decision (2.3): records are encrypted until the iPhone is first unlocked after a restart, and
    /// readable after that even while it is locked. That is what lets a set confirmed on the Watch be saved
    /// while the phone is locked in a pocket. The stricter class ("unless open") would refuse those saves.
    private static var writeOptions: Data.WritingOptions {
        #if os(iOS) || os(watchOS) || os(tvOS) || os(visionOS)
        return [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        return [.atomic]
        #endif
    }
    /// Move files written under the earlier, stricter class to the current one. Best effort; a file that
    /// cannot be changed now is rewritten with the current class on the next save anyway.
    private func applyProtection() {
        #if os(iOS) || os(watchOS) || os(tvOS) || os(visionOS)
        for file in [url, previous] where FileManager.default.fileExists(atPath: file.path) {
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: file.path)
        }
        #endif
    }

    func load() -> Loaded {
        let files = FileManager.default
        guard files.fileExists(atPath: url.path) else {
            if let earlier = readValid(previous) { return .restoredPrevious(earlier, preserved: nil) }
            return files.fileExists(atPath: previous.path) && (try? Data(contentsOf: previous)) == nil ? .unavailable : .empty
        }
        let bytes: Data
        do { bytes = try Data(contentsOf: url) } catch { return .unavailable }
        if let data = try? BackupValidation.decode(bytes) {
            // Best effort: a failed safety copy must never stop a good launch.
            try? bytes.write(to: previous, options: Self.writeOptions)
            applyProtection()
            return .ok(data)
        }
        let name = Self.preservedPrefix + UUID().uuidString + ".json"
        do { try bytes.write(to: folder.appendingPathComponent(name), options: Self.writeOptions) } catch { return .blocked }
        if let earlier = readValid(previous) { return .restoredPrevious(earlier, preserved: name) }
        return .unreadable(preserved: name)
    }

    private func readValid(_ file: URL) -> AppData? {
        guard let bytes = try? Data(contentsOf: file) else { return nil }
        return try? BackupValidation.decode(bytes)
    }

    /// Replace the main file in one atomic step. Refuses to write records that would not load again.
    func write(_ data: AppData) throws {
        try BackupValidation.validate(data)
        let bytes = try JSONEncoder().encode(data)
        guard bytes.count <= BackupValidation.maxBytes else { throw BackupValidation.Failure.invalid }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try bytes.write(to: url, options: Self.writeOptions)
    }

    /// Damaged files kept for the owner to export or send for recovery, newest first.
    func preserved() -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        func modified(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
        return all.filter { $0.lastPathComponent.hasPrefix(Self.preservedPrefix) && $0.pathExtension == "json" }
            .sorted { (modified($0), $0.lastPathComponent) > (modified($1), $1.lastPathComponent) }
    }

    /// Remove the safety copies (the previous-launch copy and every preserved damaged file). Used only when the owner deletes all data.
    func eraseSafetyCopies() {
        try? FileManager.default.removeItem(at: previous)
        for file in preserved() { try? FileManager.default.removeItem(at: file) }
    }

    /// Delete one preserved file after the owner has exported it or no longer wants it.
    func discardPreserved(_ file: URL) throws {
        guard file.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL, file.lastPathComponent.hasPrefix(Self.preservedPrefix) else { throw BackupValidation.Failure.invalid }
        try FileManager.default.removeItem(at: file)
    }
}
