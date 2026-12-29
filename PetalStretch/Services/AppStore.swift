import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppStore: ObservableObject {
    @Published var data: AppData
    @Published var errorMessage: String?
    private let fileURL: URL
    /// Flexibility photos. Stretch photos have a shelf of their own.
    let photos: PhotoShelf
    private let stretchPhotos: PhotoShelf
    private var writesAllowed = true

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PetalStretch", isDirectory: true)
        fileURL = folder.appendingPathComponent("petal-data.json")
        photos = PhotoShelf(folder: folder.appendingPathComponent("Flexibility", isDirectory: true))
        stretchPhotos = PhotoShelf(folder: folder.appendingPathComponent("Stretches", isDirectory: true))
        data = AppData(routines: Catalog.templates)
        let earlierCopy = folder.appendingPathComponent("petal-data before 2.10.json")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                let decoded = try JSONDecoder().decode(AppData.self, from: Data(contentsOf: fileURL))
                data = try decoded.checked()
                data.loadPhotos(from: stretchPhotos)
                if decoded.version < data.version {
                    // Photos move out of the main file here. The old file is kept beside it, in case a photo ever goes missing.
                    if data.hasStretchPhotos, !FileManager.default.fileExists(atPath: earlierCopy.path) {
                        try? FileManager.default.copyItem(at: fileURL, to: earlierCopy)
                    }
                    // If this fails, the old file is still there and the next save tries again.
                    save()
                }
            }
        } catch {
            writesAllowed = false
            errorMessage = "Your saved file could not be opened and has been kept intact. Changes in this launch cannot be saved. If you have a full backup, restore it in Settings. \(error.localizedDescription)"
        }
        recoverSession()
        AutoBackup.shared.use(.init(title: "Cygne Elegant backup") { [weak self] in
            guard let self, self.writesAllowed else { throw CocoaError(.fileReadCorruptFile) }
            let backup = FullBackup(data: self.data.withoutPhotoFiles()), photos = self.photos
            return { try backup.automaticFile(from: photos) }
        })
    }
    /// There is something to lose, and it could be read.
    var worthBackingUp: Bool {
        writesAllowed && (!data.history.isEmpty || !data.flex.tracks.isEmpty || !data.plan.isEmpty
            || !data.moves.isEmpty || data.routines.contains { routine in
                !Catalog.templates.contains { $0.name == routine.name }
            })
    }

    // A session in progress is kept here, so practice time survives a crash or force quit.
    private static let unfinishedKey = "unfinishedSession"
    static func keepUnfinished(_ record: SessionRecord?) {
        let bytes = record.flatMap { try? JSONEncoder().encode($0) }
        UserDefaults.standard.set(bytes, forKey: unfinishedKey)
    }
    private func recoverSession() {
        guard writesAllowed, let bytes = UserDefaults.standard.data(forKey: Self.unfinishedKey) else { return }
        guard let record = try? JSONDecoder().decode(SessionRecord.self, from: bytes) else { return }
        // A crash can also occur just after the file write, before clearing the checkpoint.
        if data.history.contains(where: { $0.id == record.id }) { Self.keepUnfinished(nil) }
        else { addRecord(record) }
    }
    func restore(_ backup: FullBackup) throws {
        let earlier = data.flex.photoIDs
        try backup.restore(to: photos) { candidate in
            if !writesAllowed, FileManager.default.fileExists(atPath: fileURL.path) {
                // The unreadable file names its stretch photos, so they are kept with it.
                let folder = fileURL.deletingLastPathComponent(), mark = UUID().uuidString
                try FileManager.default.copyItem(at: fileURL, to: folder.appendingPathComponent("petal-data unreadable \(mark).json"))
                if FileManager.default.fileExists(atPath: stretchPhotos.folder.path) {
                    try FileManager.default.copyItem(at: stretchPhotos.folder, to: folder.appendingPathComponent("Stretches unreadable \(mark)", isDirectory: true))
                }
            }
            // Persist first. A failed write must throw back to the confirmation screen.
            var filed = candidate
            try filed.filePhotos(on: stretchPhotos)
            do { try JSONEncoder().encode(filed.stored()).write(to: fileURL, options: .atomic) }
            catch { stretchPhotos.remove(filed.photoFiles.subtracting(candidate.photoFiles)); throw error }
            data = filed
            stretchPhotos.keepOnly(filed.photoFiles)
            writesAllowed = true
            Self.keepUnfinished(nil)
        }
        photos.remove(earlier.subtracting(data.flex.photoIDs))
    }

    @discardableResult func save() -> Bool {
        guard writesAllowed else { errorMessage = "Saving is disabled to protect the existing data file. Close the app and resolve the file error before editing."; return false }
        do {
            if data.hasUnfiledPhotos(on: stretchPhotos) {
                var filed = data
                try filed.filePhotos(on: stretchPhotos)
                data = filed
            }
            try JSONEncoder().encode(data.stored()).write(to: fileURL, options: .atomic)
            stretchPhotos.keepOnly(data.photoFiles)
            if let bytes = UserDefaults.standard.data(forKey: Self.unfinishedKey),
               let pending = try? JSONDecoder().decode(SessionRecord.self, from: bytes),
               data.history.contains(where: { $0.id == pending.id }) {
                Self.keepUnfinished(nil)
            }
            return true
        } catch { errorMessage = "Changes could not be saved: \(error.localizedDescription)"; return false }
    }
    func upsert(_ routine: Routine) {
        guard routine.validationError == nil else { errorMessage = routine.validationError; return }
        if let index = data.routines.firstIndex(where: { $0.id == routine.id }) {
            var updated = routine
            if routine.steps.map(\.seconds) != data.routines[index].steps.map(\.seconds) { updated.holdsSince = Date() }
            data.routines[index] = updated
        }
        else { data.routines.append(routine) }
        save()
    }
    func delete(_ routine: Routine) {
        data.routines.removeAll { $0.id == routine.id }
        if data.weeklyPlan != nil { data.plan = data.cleanedPlan() }
        save()
    }
    /// Asks about longer holds again after a few more sessions.
    func keepHolds(_ routine: Routine) {
        guard let index = data.routines.firstIndex(where: { $0.id == routine.id }) else { return }
        data.routines[index].holdsSince = Date(); save()
    }
    func setPlan(_ plan: [PlannedSession]) { data.plan = plan; save() }
    /// A new photo replaces the one the check-in had. Files are only deleted once nothing saved needs them.
    func saveCheckIn(_ entry: FlexEntry, newPhoto: Data?) throws {
        var entry = entry
        if let newPhoto {
            let id = UUID()
            try photos.save(newPhoto, as: id)
            entry.photo = id
        }
        guard changeFlexibility({ $0.save(entry) }) else {
            if newPhoto != nil, let id = entry.photo { photos.remove([id]) }
            throw StoreError.message(errorMessage ?? "Your check-in could not be saved.")
        }
    }
    @discardableResult func changeFlexibility(_ change: (inout FlexibilityLog) -> Void) -> Bool {
        let earlier = data.flexibility
        change(&data.flex)
        guard save() else { data.flexibility = earlier; return false }
        if let earlier { photos.remove(earlier.photoIDs.subtracting(data.flex.photoIDs)) }
        return true
    }
    func favorite(_ id: UUID) {
        guard let i = data.routines.firstIndex(where: { $0.id == id }) else { return }
        data.routines[i].isFavorite.toggle(); save()
    }
    func addRecord(_ record: SessionRecord) {
        guard !data.history.contains(where: { $0.id == record.id }) else { return }
        Self.keepUnfinished(record)
        data.history.insert(record, at: 0)
        save()
    }
    func updateRecord(_ record: SessionRecord) {
        if let i = data.history.firstIndex(where: { $0.id == record.id }) { data.history[i] = record; save() }
    }
    func saveMove(_ step: StretchStep) {
        guard Routine(steps: [step]).validationError == nil else { return }
        data.saveMove(step)
        save()
    }
    func removeMove(_ id: UUID) {
        data.savedMoves = data.moves.filter { $0.id != id }
        save()
    }
    func readFile(_ url: URL) throws -> ImportedFile {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= FileLimit.backup else { throw StoreError.message("Choose a file smaller than 250 MB.") }
        return try ImportedFile.read(Data(contentsOf: url))
    }
    func importRoutines(_ routines: [Routine], moves: [StretchStep]) {
        for move in moves { data.saveMove(move.freshCopy()) }
        for var routine in routines {
            routine.id = UUID(); routine.createdAt = Date()
            routine.steps = routine.steps.map { var step = $0; step.id = UUID(); return step }
            data.routines.append(routine)
        }
        save()
    }
    var weeklySessions: Int {
        let interval = Calendar.current.dateInterval(of: .weekOfYear, for: Date())
        return interval.map { WeekPlan.sessions(data.history, in: $0).count } ?? 0
    }
    var streak: Int {
        practiceStreak(data.history, today: Date(), calendar: .current)
    }
}

enum StoreError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
}

struct RoutineDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let archive: RoutineArchive
    init(routines: [Routine], savedMoves: [StretchStep]? = nil) {
        archive = RoutineArchive(routines: routines.map { $0.withoutPhotoFiles() }, savedMoves: savedMoves?.map { $0.withoutPhotoFile() })
    }
    init(configuration: ReadConfiguration) throws {
        archive = try RoutineArchive.readTransfer(configuration.file.regularFileContents ?? Data())
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let data = try JSONEncoder().encode(archive)
        guard data.count <= 50_000_000, archive.routines.count <= 200 else {
            throw TransferError.issue("This export exceeds the 50 MB or 200 routine limit. Export individual routines instead.")
        }
        return FileWrapper(regularFileWithContents: data)
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let backup: FullBackup
    private var photos: PhotoShelf?
    init(_ data: AppData, photos: PhotoShelf) { backup = FullBackup(data: data.withoutPhotoFiles()); self.photos = photos }
    init(configuration: ReadConfiguration) throws {
        backup = try JSONDecoder().decode(FullBackup.self, from: configuration.file.regularFileContents ?? Data())
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try backup.withPhotos(from: photos).file())
    }
}

/// Any file that Settings can save.
enum SettingsExport: FileDocument {
    case routines(RoutineDocument), backup(BackupDocument)
    static var readableContentTypes: [UTType] { [.json] }
    init(configuration: ReadConfiguration) throws { self = .backup(try BackupDocument(configuration: configuration)) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        switch self {
        case .routines(let file): return try file.fileWrapper(configuration: configuration)
        case .backup(let file): return try file.fileWrapper(configuration: configuration)
        }
    }
    var filename: String {
        switch self {
        case .routines: return "Cygne-Elegant-Routines"
        case .backup: return "Cygne-Elegant-Backup"
        }
    }
    var confirmation: String {
        switch self {
        case .routines: return "Your routines have been exported."
        case .backup: return "Your backup has been saved."
        }
    }
}
