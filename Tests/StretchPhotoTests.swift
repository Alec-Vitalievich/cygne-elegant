import Foundation

/// Stretch photos in files of their own, and everything saved by earlier versions.
enum StretchPhotoTests {
    static func run() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stretch-photos-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let shelf = PhotoShelf(folder: folder)
        func files() -> Int { ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).count }
        let sea = Data([1, 2, 3]), sky = Data([4, 5, 6])
        func text(_ data: AppData) throws -> String { String(decoding: try JSONEncoder().encode(data), as: UTF8.self) }

        // As version 2.9 saved it, with the photos inside.
        let id = UUID().uuidString
        let older = """
        {"version":5,"history":[],"preferences":{"beeps":true,"countdown":true,"voice":true,"haptics":false,"ambient":false,"keepAwake":true,"weeklyGoal":3,"reminderEnabled":false,"reminderHour":19,"reminderMinute":0},
        "routines":[{"id":"\(UUID().uuidString)","name":"R","subtitle":"","symbol":"sparkles","rounds":1,"prepareSeconds":5,"restSeconds":5,"isFavorite":false,"createdAt":0,"steps":[
        {"id":"\(id)","name":"A","seconds":30,"bothSides":false,"area":"Full body","pose":"custom","instructions":"","photoData":"AQID"},
        {"id":"\(UUID().uuidString)","name":"B","seconds":30,"bothSides":false,"area":"Full body","pose":"custom","instructions":""}]}],
        "savedMoves":[{"id":"\(id)","name":"A","seconds":30,"bothSides":false,"area":"Full body","pose":"custom","instructions":"","photoData":"BAUG"}]}
        """
        var data = try JSONDecoder().decode(AppData.self, from: Data(older.utf8)).checked()
        expect(data.version == AppData.currentVersion && data.routines[0].steps[0].photoData == sea && data.moves[0].photoData == sky, "A 2.9 save opens with its photos")
        expect(data.hasStretchPhotos && data.hasUnfiledPhotos(on: shelf), "They still need files")
        try data.filePhotos(on: shelf)
        expect(files() == 2 && data.photoFiles.count == 2 && !data.hasUnfiledPhotos(on: shelf), "One file each")
        expect(data.routines[0].steps[0].photoData == sea, "They stay in memory")
        try data.filePhotos(on: shelf)
        expect(files() == 2, "Filed once")

        let saved = try JSONEncoder().encode(data.stored())
        expect(!String(decoding: saved, as: UTF8.self).contains("photoData"), "The main file holds no photos")
        var opened = try JSONDecoder().decode(AppData.self, from: saved).checked()
        expect(opened.missesPhotos, "Not loaded yet")
        opened.loadPhotos(from: shelf)
        expect(opened.routines == data.routines && opened.moves == data.moves && !opened.missesPhotos, "Everything comes back")

        // Backups and exports carry the photos, as in every version.
        let backup = try JSONEncoder().encode(FullBackup(data: opened.withoutPhotoFiles()))
        expect(!String(decoding: backup, as: UTF8.self).contains("photoFile"), "No file names leave the iPhone")
        guard case .backup(let back) = try ImportedFile.read(backup) else { expect(false, "Reads the backup"); return }
        expect(back.data.routines[0].steps[0].photoData == sea && back.data.moves[0].photoData == sky && back.data.photoFiles.isEmpty, "A backup restores the photos")
        guard case .backup(let named) = try ImportedFile.read(JSONEncoder().encode(FullBackup(data: opened))) else { expect(false, "Reads it"); return }
        expect(named.data.photoFiles.isEmpty, "A name from another iPhone is dropped")
        guard case .backup(let from29) = try ImportedFile.read(Data("{\"format\":\"CygneElegant.backup\",\"version\":1,\"data\":\(older)}".utf8)) else { expect(false, "Reads a 2.9 backup"); return }
        expect(from29.data.routines[0].steps[0].photoData == sea && from29.data.moves[0].photoData == sky, "A 2.9 backup restores its photos")

        // Replacing, sharing and removing.
        let draft = opened.routines[0].steps[0]
        opened.routines.append(opened.routines[0].duplicated())
        expect(!opened.hasUnfiledPhotos(on: shelf), "A copy shares the file")
        opened.routines[0].steps[0].photoData = sky
        expect(opened.routines[0].steps[0].photoFile == nil && opened.hasUnfiledPhotos(on: shelf), "A new photo needs a new file")
        try opened.filePhotos(on: shelf); shelf.keepOnly(opened.photoFiles)
        expect(files() == 3 && opened.routines[1].steps[0].photoFile.flatMap(shelf.read) == sea, "The copy keeps the old one")
        opened.routines.remove(at: 1); shelf.keepOnly(opened.photoFiles)
        expect(files() == 2, "A photo nothing uses goes")
        opened.routines[0].steps[0] = draft
        expect(opened.hasUnfiledPhotos(on: shelf), "An old draft names a file that has gone")
        try opened.filePhotos(on: shelf); shelf.keepOnly(opened.photoFiles)
        expect(opened.routines[0].steps[0].photoFile.flatMap(shelf.read) == sea, "Its photo is written again")
        opened.routines[0].steps[0].photoData = nil; opened.savedMoves = nil; shelf.keepOnly(opened.photoFiles)
        let bare = try text(opened.stored())
        expect(files() == 0 && !bare.contains("photoFile"), "Removed photos leave nothing behind")

        // A file that can’t be read keeps its name for next time.
        shelf.remove(data.photoFiles)
        var unread = try JSONDecoder().decode(AppData.self, from: saved).checked()
        unread.loadPhotos(from: shelf)
        expect(unread.missesPhotos && unread.stored().photoFiles == data.photoFiles && !unread.hasUnfiledPhotos(on: shelf), "A missing photo isn't forgotten")
        expect((try? FullBackup(data: unread).automaticFile(from: shelf)) == nil, "Unreadable stretch files cannot replace a good backup")
        let flex = PhotoShelf(folder: folder.appendingPathComponent("Checkins"))
        var incoming = back
        let track = FlexTrack(name: "Split"), key = UUID()
        incoming.data.flex.save(track)
        incoming.data.flex.save(FlexEntry(trackID: track.id, photo: key))
        try flex.save(sea, as: key)
        incoming.photos = [key.uuidString: sky]
        let before = files()
        do {
            try incoming.restore(to: flex, stretches: shelf) { _ in throw CocoaError(.fileWriteOutOfSpace) }
            expect(false, "A failed journal write must throw")
        } catch {}
        expect(files() == before && flex.read(key) == sea, "A failed restore leaves both shelves intact")
        try incoming.restore(to: flex, stretches: shelf) { candidate in
            var loaded = candidate.stored()
            loaded.loadPhotos(from: shelf)
            expect(loaded.routines[0].steps[0].photoData == sea && loaded.moves[0].photoData == sky, "The new journal reloads stretch and saved move photos")
            expect(loaded.flex.entries.first?.photo.flatMap(flex.read) == sky, "A changed check-in uses its own photo")
            let bytes = try FullBackup(data: loaded).automaticFile(from: flex)
            expect(!String(decoding: bytes, as: UTF8.self).contains("photoFile"), "Automatic copies carry photo bytes without local references")
        }
        // If a photo can’t be written, nothing half done is left.
        try Data().write(to: folder.deletingLastPathComponent().appendingPathComponent(folder.lastPathComponent + "-file"))
        let blocked = PhotoShelf(folder: folder.deletingLastPathComponent().appendingPathComponent(folder.lastPathComponent + "-file"))
        defer { try? FileManager.default.removeItem(at: blocked.folder) }
        var stuck = back.data
        expect((try? stuck.filePhotos(on: blocked)) == nil && stuck.routines[0].steps[0].photoData == sea, "A failed save keeps the photos in memory")
    }
}
