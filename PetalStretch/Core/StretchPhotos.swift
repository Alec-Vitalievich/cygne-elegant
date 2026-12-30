import Foundation

/// Stretch photos stay in memory with their stretch, and each has its own file on the PhotoShelf.
/// The main file only names them, so saving a small change doesn’t rewrite every photo.
extension StretchStep {
    func withoutPhotoFile() -> StretchStep { var copy = self; copy.photoFile = nil; return copy }
    fileprivate mutating func set(photo: Data?, file: UUID?) {
        photoData = photo
        photoFile = file
    }
}

extension Routine {
    func withoutPhotoFiles() -> Routine { var copy = self; copy.steps = steps.map { $0.withoutPhotoFile() }; return copy }
}

extension PhotoShelf {
    func has(_ id: UUID) -> Bool { FileManager.default.fileExists(atPath: url(id).path) }
    /// Removes photos that nothing saved needs any more.
    func keepOnly(_ ids: Set<UUID>) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        remove(names.compactMap { UUID(uuidString: String($0.prefix(while: { $0 != "." }))) }.filter { !ids.contains($0) })
    }
}

extension AppData {
    private var allSteps: [StretchStep] { allRoutines.flatMap(\.steps) + moves }
    private mutating func changeSteps(_ change: (inout StretchStep) throws -> Void) rethrows {
        for r in routines.indices { for s in routines[r].steps.indices { try change(&routines[r].steps[s]) } }
        if var deleted = deletedRoutines {
            for r in deleted.indices { for s in deleted[r].steps.indices { try change(&deleted[r].steps[s]) } }
            deletedRoutines = deleted
        }
        guard var kept = savedMoves else { return }
        for m in kept.indices { try change(&kept[m]) }
        savedMoves = kept
    }

    var photoFiles: Set<UUID> { Set(allSteps.compactMap(\.photoFile)) }
    var hasStretchPhotos: Bool { allSteps.contains { $0.photoData != nil } }
    /// A named file that couldn’t be read. Its name is kept, in case it can be next time.
    var missesPhotos: Bool { allSteps.contains { $0.photoFile != nil && $0.photoData == nil } }
    /// An old draft can name a file that has since been removed, so this looks for the file too.
    func hasUnfiledPhotos(on shelf: PhotoShelf) -> Bool {
        allSteps.contains { step in step.photoData != nil && !(step.photoFile.map(shelf.has) ?? false) }
    }
    /// Gives every photo a file. If one can’t be written, the new ones are taken off again.
    mutating func filePhotos(on shelf: PhotoShelf) throws {
        var added: [UUID] = []
        do {
            try changeSteps { step in
                guard let photo = step.photoData, !(step.photoFile.map(shelf.has) ?? false) else { return }
                let id = UUID()
                try shelf.save(photo, as: id)
                added.append(id)
                step.photoFile = id
            }
        } catch {
            shelf.remove(added)
            throw error
        }
    }
    mutating func loadPhotos(from shelf: PhotoShelf) {
        changeSteps { step in
            guard let file = step.photoFile, step.photoData == nil else { return }
            step.set(photo: shelf.read(file), file: file)
        }
    }
    /// What the main file holds: names of photo files in place of the photos.
    func stored() -> AppData {
        var copy = self
        copy.changeSteps { step in if let file = step.photoFile { step.set(photo: nil, file: file) } }
        return copy
    }
    /// For backups, which carry the photos themselves.
    func withoutPhotoFiles() -> AppData {
        var copy = self
        copy.changeSteps { $0.photoFile = nil }
        return copy
    }
}

extension FullBackup {
    /// Write both sets of photos before replacing the journal. Roll back only files
    /// created for this restore, leaving the installed library usable on failure.
    func restore(to photos: PhotoShelf, stretches: PhotoShelf, commit: (AppData) throws -> Void) throws {
        try restore(to: photos) { candidate in
            var filed = candidate.withoutPhotoFiles()
            try filed.filePhotos(on: stretches)
            do { try commit(filed) }
            catch {
                stretches.remove(filed.photoFiles)
                throw error
            }
        }
    }
}
