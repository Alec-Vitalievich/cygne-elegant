import Foundation

enum TransferError: LocalizedError {
    case issue(String)
    var errorDescription: String? {
        switch self { case .issue(let text): return text }
    }
}

extension StretchStep {
    /// Fill missing pictures only for unambiguous names. A photo or personal cue still wins.
    func matchingArtwork() -> StretchStep {
        var copy = self
        var key = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in [" · left", " · right"] where key.hasSuffix(suffix) {
            key.removeLast(suffix.count)
        }
        guard let entry = Catalog.entries.first(where: { $0.pose.title.lowercased() == key || $0.aliases.contains(key) }) else { return self }
        if pose == .custom || (entry.pose == .foldLunge && [Pose.lunge, .forwardLunge, .standingFold, .reverseLunge, .seatedHamstring, .hamstring].contains(pose)) {
            copy.pose = entry.pose
            if entry.pose == .foldLunge, instructions == Catalog.entries.first(where: { $0.pose == pose })?.instructions {
                copy.instructions = entry.instructions
            }
        }
        return copy
    }
}

extension Routine {
    func matchingArtwork() -> Routine {
        var copy = self
        copy.steps = steps.map { $0.matchingArtwork() }
        return copy
    }
}

extension RoutineArchive {
    static func readTransfer(_ data: Data) throws -> RoutineArchive {
        guard data.count <= 50_000_000 else { throw TransferError.issue("The maximum transfer size is 50 MB.") }
        var archive = try JSONDecoder().decode(RoutineArchive.self, from: data)
        guard archive.format == "PetalStretch.routines", (1...3).contains(archive.version),
              archive.routines.count <= 200, !archive.routines.isEmpty || !(archive.savedMoves ?? []).isEmpty else {
            throw TransferError.issue("Select a Cygne Élégant routine export.")
        }
        for routine in archive.routines {
            if let error = routine.validationError { throw TransferError.issue(error) }
        }
        for move in archive.savedMoves ?? [] {
            if let error = Routine(steps: [move]).validationError { throw TransferError.issue(error) }
        }
        // A file name from another iPhone means nothing here.
        archive.routines = archive.routines.map { $0.withoutPhotoFiles() }
        archive.savedMoves = archive.savedMoves?.map { $0.withoutPhotoFile() }
        if archive.version <= 2 {
            archive.routines = archive.routines.map { $0.matchingArtwork() }
        }
        return archive
    }
}

/// Everything in the app, for moving to another iPhone. Restoring replaces the current data.
/// Routine exports stay separate, because people share those with friends.
struct FullBackup: Codable {
    static let currentFormat = "CygneElegant.backup"
    var format = FullBackup.currentFormat
    var version = 1
    var data: AppData
    /// Flexibility photos by their identifier. Missing when there are none.
    var photos: [String: Data]?
}

enum ImportedFile {
    case routines(RoutineArchive)
    case backup(FullBackup)

    static func read(_ bytes: Data) throws -> ImportedFile {
        struct Header: Decodable { var format: String?; var version: Int? }
        let unreadable = TransferError.issue("This file isn’t a Cygne Élégant backup or routine export, or part of it is missing. Nothing in the app has changed.")
        guard bytes.count <= FileLimit.backup else { throw TransferError.issue("The maximum backup size is 250 MB.") }
        guard let header = try? JSONDecoder().decode(Header.self, from: bytes), let format = header.format else { throw unreadable }
        guard format == FullBackup.currentFormat else {
            do { return .routines(try RoutineArchive.readTransfer(bytes)) }
            catch is DecodingError { throw unreadable }
        }
        guard header.version == 1 else { throw TransferError.issue("This backup was made by a newer version. Update Cygne Élégant before restoring it.") }
        guard var backup = try? JSONDecoder().decode(FullBackup.self, from: bytes) else { throw unreadable }
        backup.data = try backup.data.checked().withoutPhotoFiles()
        return .backup(backup)
    }
}

enum FileLimit { static let backup = 250_000_000 }

extension AppData {
    /// Validates data from the saved file or a backup, then upgrades it to the current version.
    func checked() throws -> AppData {
        guard (1...AppData.currentVersion).contains(version) else { throw TransferError.issue("This data was saved by a newer version. Update Cygne Élégant before editing it.") }
        guard allRoutines.allSatisfy({ $0.validationError == nil }), Set(allRoutines.map(\.id)).count == allRoutines.count else {
            throw TransferError.issue("The saved routines could not be validated.")
        }
        guard Set(moves.map(\.id)).count == moves.count,
              moves.allSatisfy({ Routine(steps: [$0]).validationError == nil }) else {
            throw TransferError.issue("The saved moves could not be validated.")
        }
        var total = 0, areas: [String: Int] = [:]
        var recordIDs = Set<UUID>()
        for record in history {
            let sum = total.addingReportingOverflow(record.practicedSeconds)
            guard !sum.overflow, record.practicedSeconds >= 0, recordIDs.insert(record.id).inserted else {
                throw TransferError.issue("The saved journal has invalid times or repeated entries.")
            }
            total = sum.partialValue
            for (area, seconds) in record.areaSeconds ?? [:] {
                let next = areas[area, default: 0].addingReportingOverflow(seconds)
                guard seconds >= 0, !next.overflow else {
                    throw TransferError.issue("The saved journal has invalid time by body area.")
                }
                areas[area] = next.partialValue
            }
        }
        var copy = self
        copy.preferences.weekdayMinutes = preferences.weekdayMinutes?.filter { (1...7).contains($0.key) && (0..<1440).contains($0.value) }
        copy.migrateToCurrentVersion()
        copy.flexibility = flexibility?.cleaned()
        if weeklyPlan != nil { copy.plan = cleanedPlan() }
        return copy
    }
}
