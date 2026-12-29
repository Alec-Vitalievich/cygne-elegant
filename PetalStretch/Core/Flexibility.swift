import Foundation

enum FlexUnit: String, Codable, CaseIterable, Identifiable {
    case centimetres = "cm", inches = "in", degrees = "°"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .centimetres: return "Centimetres"
        case .inches: return "Inches"
        case .degrees: return "Degrees"
        }
    }
}

/// Something someone is becoming more flexible in, such as their front splits.
struct FlexTrack: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    /// How to measure it the same way each time.
    var how = ""
    var pose: Pose = .custom
    var unit: FlexUnit = .centimetres
    var lowerIsBetter = true
    var bothSides = false
    var createdAt = Date()

    var validationError: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give this a name." }
        if name.count > 100 || how.count > 1000 { return "Please shorten the name or the measuring note." }
        return nil
    }
    /// "8 cm", "45°", or "3 cm past" for an oversplit.
    func text(_ value: Double) -> String {
        lowerIsBetter && value < 0 ? amount(value) + " past" : (value < 0 ? "−" : "") + amount(value)
    }
    private func amount(_ value: Double) -> String {
        abs(value).formatted(.number.precision(.fractionLength(0...1))) + (unit == .degrees ? "" : " ") + unit.rawValue
    }
    /// Compares two measurements in words, without judging a step back.
    func change(from first: Double, to latest: Double) -> String {
        let gain = FlexNumber.tidy(lowerIsBetter ? first - latest : latest - first)
        if gain == 0 { return "The same as" }
        return amount(gain) + " " + (lowerIsBetter ? (gain > 0 ? "closer than" : "further away than") : (gain > 0 ? "more than" : "less than"))
    }

    static let ideas: [FlexTrack] = [
        FlexTrack(name: "Front splits", how: "Measure from the floor up to your hips, facing forward. 0 means flat.", pose: .frontSplits, bothSides: true),
        FlexTrack(name: "Middle splits", how: "Measure from the floor up to your hips. 0 means flat.", pose: .middleSplits),
        FlexTrack(name: "Forward fold", how: "Stand and fold with your knees the same way each time. Measure from the floor up to your fingertips. 0 means touching.", pose: .standingFold),
        FlexTrack(name: "Pancake", how: "Sit with your legs wide and fold forward. Measure from the floor up to your chest. 0 means flat.", pose: .pancake),
        FlexTrack(name: "Butterfly", how: "Sit tall with your feet together. Measure from the floor up to your knee.", pose: .butterfly, bothSides: true),
        FlexTrack(name: "Bridge", how: "Measure from your heels to your fingertips.", pose: .straightBridge),
        FlexTrack(name: "Arabesque height", how: "Measure from the floor up to your toes.", pose: .arabesque, lowerIsBetter: false, bothSides: true),
    ]
}

/// One dated check-in: a measurement, a photo or both. Photos are files on the PhotoShelf.
struct FlexEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var trackID: UUID
    var date = Date()
    /// "Left" or "Right", or nothing when the two aren’t kept apart.
    var side: String?
    var value: Double?
    var photo: UUID?
    var note = ""
}

/// The first, latest and best measurement of one side.
struct FlexSummary: Equatable {
    let side: String?
    let first: FlexEntry
    let latest: FlexEntry
    let best: Double
    let count: Int
}

struct FlexibilityLog: Codable, Equatable {
    var tracks: [FlexTrack] = []
    var entries: [FlexEntry] = []

    /// Oldest first.
    func entries(for track: UUID) -> [FlexEntry] {
        entries.filter { $0.trackID == track }.sorted { $0.date < $1.date }
    }
    var photoIDs: Set<UUID> { Set(entries.compactMap(\.photo)) }

    func summaries(for track: FlexTrack) -> [FlexSummary] {
        let measured = entries(for: track.id).filter { $0.value != nil }
        return [nil, "Left", "Right"].compactMap { side in
            let own = measured.filter { $0.side == side }, values = own.compactMap(\.value)
            guard let first = own.first, let latest = own.last,
                  let best = track.lowerIsBetter ? values.min() : values.max() else { return nil }
            return FlexSummary(side: side, first: first, latest: latest, best: best, count: own.count)
        }
    }
    /// The side whose last check-in is longer ago, so two in a row cover both.
    func nextSide(for track: FlexTrack) -> String? {
        guard track.bothSides else { return nil }
        let own = entries(for: track.id)
        guard let left = own.last(where: { $0.side == "Left" }) else { return "Left" }
        guard let right = own.last(where: { $0.side == "Right" }) else { return "Right" }
        return left.date <= right.date ? "Left" : "Right"
    }
    /// The first and latest photo, of the same side where there are two.
    func photosToCompare(for track: UUID) -> (before: FlexEntry, after: FlexEntry)? {
        let photos = entries(for: track).filter { $0.photo != nil }
        guard photos.count > 1, let latest = photos.last else { return nil }
        let before = photos.first { $0.side == latest.side && $0.id != latest.id } ?? photos[0]
        return (before, latest)
    }

    mutating func save(_ track: FlexTrack) {
        if let index = tracks.firstIndex(where: { $0.id == track.id }) { tracks[index] = track } else { tracks.append(track) }
    }
    mutating func save(_ entry: FlexEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) { entries[index] = entry } else { entries.append(entry) }
    }
    mutating func remove(track: UUID) {
        tracks.removeAll { $0.id == track }
        entries.removeAll { $0.trackID == track }
    }
    /// Leaves out repeated items and check-ins that belong to nothing, so one bad entry can’t block the whole file.
    func cleaned() -> FlexibilityLog {
        var ids = Set<UUID>(), copy = FlexibilityLog()
        copy.tracks = tracks.filter { ids.insert($0.id).inserted }
        let known = ids
        copy.entries = entries.filter { known.contains($0.trackID) && ids.insert($0.id).inserted }
        return copy
    }
}

enum FlexNumber {
    static let limit = 400.0
    /// One decimal is as fine as a tape measure gets.
    static func tidy(_ value: Double) -> Double {
        let rounded = (value * 10).rounded() / 10
        return rounded == 0 ? 0 : rounded
    }
    /// Reads what was typed, with a point or a comma and in any script’s digits. Nil if it isn’t a usable number.
    static func parse(_ text: String) -> Double? {
        var plain = ""
        for character in text.trimmingCharacters(in: .whitespacesAndNewlines) {
            if let digit = character.wholeNumberValue, (0...9).contains(digit) { plain += String(digit) }
            else if ".,٫".contains(character) { plain += "." }
            else { return nil }
        }
        guard plain.contains(where: \.isNumber), let value = Double(plain), value <= limit else { return nil }
        return tidy(value)
    }
}

/// Keeps each flexibility photo in its own file, so saving the app’s data doesn’t rewrite them.
struct PhotoShelf {
    let folder: URL
    func url(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString + ".jpg") }
    func save(_ data: Data, as id: UUID) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: url(id), options: .atomic)
    }
    func read(_ id: UUID) -> Data? { try? Data(contentsOf: url(id)) }
    func remove(_ ids: some Sequence<UUID>) {
        for id in ids { try? FileManager.default.removeItem(at: url(id)) }
    }
}

extension FullBackup {
    /// Adds the photos the check-ins use. One that is missing doesn’t stop the backup.
    func withPhotos(from shelf: PhotoShelf?) -> FullBackup {
        guard let shelf else { return self }
        var copy = self, found: [String: Data] = [:]
        for id in data.flex.photoIDs { found[id.uuidString] = shelf.read(id) }
        copy.photos = found.isEmpty ? nil : found
        return copy
    }
    var missingPhotoCount: Int {
        data.flex.photoIDs.filter { photos?[$0.uuidString]?.isEmpty != false }.count
    }

    /// Stage only referenced images. A failed save must leave the existing files intact,
    /// even when the backup uses the same photo identifiers as the current installation.
    func restore(to shelf: PhotoShelf, commit: (AppData) throws -> Void) throws {
        var candidate = try data.checked()
        var added: [UUID] = []
        var replacements: [UUID: UUID] = [:]
        do {
            for id in candidate.flex.photoIDs {
                guard let bytes = photos?[id.uuidString], !bytes.isEmpty else { continue }
                var target = id
                if FileManager.default.fileExists(atPath: shelf.url(id).path) {
                    if shelf.read(id) == bytes { continue }
                    target = UUID()
                    replacements[id] = target
                }
                try shelf.save(bytes, as: target)
                added.append(target)
            }
            if var log = candidate.flexibility, !replacements.isEmpty {
                for index in log.entries.indices {
                    if let old = log.entries[index].photo, let new = replacements[old] {
                        log.entries[index].photo = new
                    }
                }
                candidate.flexibility = log
            }
            try commit(candidate)
        } catch {
            shelf.remove(added)
            throw error
        }
    }

    func file(sorted: Bool = false) throws -> Data {
        let encoder = JSONEncoder()
        if sorted { encoder.outputFormatting = .sortedKeys }
        let bytes = try encoder.encode(self)
        guard bytes.count <= FileLimit.backup else { throw TransferError.issue("This backup is over 250 MB. Remove some photos and try again.") }
        return bytes
    }

    func automaticFile(from shelf: PhotoShelf) throws -> Data {
        guard !data.missesPhotos else {
            throw TransferError.issue("A stretch photo could not be read. Your previous backup has been kept.")
        }
        var backup = withPhotos(from: shelf)
        backup.data = data.withoutPhotoFiles()
        guard backup.missingPhotoCount == 0 else {
            throw TransferError.issue("A check-in photo could not be read. Your previous backup has been kept. Check your photos in Progress and try again.")
        }
        return try backup.file(sorted: true)
    }
}
