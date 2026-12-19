import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppStore: ObservableObject {
    @Published var data: AppData
    @Published var errorMessage: String?
    private let fileURL: URL
    private var writesAllowed = true

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PetalStretch", isDirectory: true)
        fileURL = folder.appendingPathComponent("petal-data.json")
        data = AppData(routines: Catalog.templates)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                var decoded = try JSONDecoder().decode(AppData.self, from: Data(contentsOf: fileURL))
                guard (1...4).contains(decoded.version) else { throw StoreError.message("This data was saved by a newer version. Update cygne élégant before editing it.") }
                guard decoded.routines.allSatisfy({ $0.validationError == nil }), Set(decoded.routines.map(\.id)).count == decoded.routines.count else { throw StoreError.message("The saved routines could not be validated.") }
                guard Set(decoded.moves.map(\.id)).count == decoded.moves.count,
                      decoded.moves.allSatisfy({ Routine(steps: [$0]).validationError == nil }) else {
                    throw StoreError.message("The saved moves could not be validated.")
                }
                let needsMigration = decoded.version < 4
                decoded.migrateToCurrentVersion()
                data = decoded
                if needsMigration { try JSONEncoder().encode(data).write(to: fileURL, options: .atomic) }
            }
        } catch {
            writesAllowed = false
            errorMessage = "Your saved file could not be opened and has been kept intact. Changes in this launch cannot be saved. \(error.localizedDescription)"
        }
    }

    func save() {
        guard writesAllowed else { errorMessage = "Saving is disabled to protect the existing data file. Close the app and resolve the file error before editing."; return }
        do { try JSONEncoder().encode(data).write(to: fileURL, options: .atomic) }
        catch { errorMessage = "Changes could not be saved: \(error.localizedDescription)" }
    }
    func upsert(_ routine: Routine) {
        guard routine.validationError == nil else { errorMessage = routine.validationError; return }
        if let index = data.routines.firstIndex(where: { $0.id == routine.id }) { data.routines[index] = routine }
        else { data.routines.append(routine) }
        save()
    }
    func delete(_ routine: Routine) { data.routines.removeAll { $0.id == routine.id }; save() }
    func favorite(_ id: UUID) {
        guard let i = data.routines.firstIndex(where: { $0.id == id }) else { return }
        data.routines[i].isFavorite.toggle(); save()
    }
    func addRecord(_ record: SessionRecord) {
        guard !data.history.contains(where: { $0.id == record.id }) else { return }
        data.history.insert(record, at: 0); save()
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
    func readArchive(_ url: URL) throws -> RoutineArchive {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 50_000_000 else { throw StoreError.message("Choose a routine file smaller than 50 MB.") }
        let archive = try JSONDecoder().decode(RoutineArchive.self, from: Data(contentsOf: url))
        guard archive.format == "PetalStretch.routines", (1...3).contains(archive.version), archive.routines.count <= 200, !archive.routines.isEmpty || !(archive.savedMoves ?? []).isEmpty else { throw StoreError.message("This is not a supported cygne élégant routine file.") }
        for routine in archive.routines { if let error = routine.validationError { throw StoreError.message(error) } }
        for move in archive.savedMoves ?? [] {
            if let error = Routine(steps: [move]).validationError { throw StoreError.message(error) }
        }
        return archive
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
        return data.history.filter { record in interval?.contains(record.date) == true && record.practicedSeconds >= 30 }.count
    }
    var streak: Int {
        let calendar = Calendar.current
        let days = Set(data.history.filter { $0.practicedSeconds >= 30 }.map { calendar.startOfDay(for: $0.date) })
        var day = calendar.startOfDay(for: Date())
        if !days.contains(day) { day = calendar.date(byAdding: .day, value: -1, to: day)! }
        var count = 0
        while days.contains(day) { count += 1; day = calendar.date(byAdding: .day, value: -1, to: day)! }
        return count
    }
}

enum StoreError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
}

struct RoutineDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var routines: [Routine]
    var savedMoves: [StretchStep]?
    init(routines: [Routine], savedMoves: [StretchStep]? = nil) {
        self.routines = routines
        self.savedMoves = savedMoves
    }
    init(configuration: ReadConfiguration) throws {
        let contents = configuration.file.regularFileContents ?? Data()
        let archive = try JSONDecoder().decode(RoutineArchive.self, from: contents)
        routines = archive.routines
        savedMoves = archive.savedMoves
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return FileWrapper(regularFileWithContents: try encoder.encode(RoutineArchive(routines: routines, savedMoves: savedMoves)))
    }
}
