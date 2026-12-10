import Foundation

/// All database writes are serialized and committed only after validation succeeds.
public actor DiaryRepository {
    public nonisolated let root: URL
    public nonisolated var photos: URL { root.appendingPathComponent("photos", isDirectory: true) }
    public init(root: URL) throws {
        self.root = root
        try FileManager.default.createDirectory(at: root.appendingPathComponent("photos"), withIntermediateDirectories: true)
    }
    public func load() throws -> DiaryData {
        let url = root.appendingPathComponent("diary.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return DiaryData() }
        return try DiaryData.decode(Data(contentsOf: url))
    }
    public func save(_ data: DiaryData) throws {
        let bytes = try data.encoded()
        for name in data.photoNames {
            try require(DiaryData.validPhotoName(name) && FileManager.default.fileExists(atPath: photos.appendingPathComponent(name).path), "记录引用的照片不存在")
        }
        try bytes.write(to: root.appendingPathComponent("diary.json"), options: .atomic)
    }
    public func addPhoto(_ bytes: Data) throws -> String {
        try require(!bytes.isEmpty && bytes.count <= DiaryData.maxBytes, "单张照片不能超过 16 MB")
        let name = UUID().uuidString + ".jpg"
        try bytes.write(to: photos.appendingPathComponent(name), options: .atomic)
        return name
    }
    /// New photo names make interruption safe: no existing file is overwritten before the database commit.
    public func restore(data: DiaryData, stagedPhotos: URL) throws -> DiaryData {
        var imported = data
        try imported.validate()
        var added: [URL] = []
        var renamed: [String: String] = [:]
        do {
            for old in imported.photoNames {
                let name = UUID().uuidString + ".jpg"
                let destination = photos.appendingPathComponent(name)
                added.append(destination)
                try FileManager.default.copyItem(at: stagedPhotos.appendingPathComponent(old), to: destination)
                renamed[old] = name
            }
            for index in imported.entries.indices { imported.entries[index].photos = imported.entries[index].photos.map { renamed[$0]! } }
            for index in imported.reminders.indices { imported.reminders[index].lastNotified = "" }
            try save(imported)
            return imported
        } catch {
            for url in added { try? FileManager.default.removeItem(at: url) }
            throw error
        }
    }
}
