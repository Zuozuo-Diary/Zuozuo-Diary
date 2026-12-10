import SwiftUI
import Observation
import ImageIO
import ZuozuoCore

@Observable @MainActor
final class DiaryStore {
    private(set) var data = DiaryData()
    var selectedID: String
    private let preferences: UserDefaults
    var busy = false
    var loaded = false
    var loadError: String?
    var message: String?
    let repository: DiaryRepository?
    let backups = BackupService()
    let notifications: NotificationService
    var pet: Pet? { data.pets.first { $0.id == selectedID } ?? data.pets.first }
    var petID: String { pet?.id ?? "" }
    var entries: [Entry] { DiaryReports.filter(data, petID: petID) }
    init(root: URL? = nil, preferences: UserDefaults = .standard, notifications: NotificationService? = nil) {
        self.preferences = preferences
        selectedID = preferences.string(forKey: "selectedPet") ?? ""
        self.notifications = notifications ?? NotificationService(preferences: preferences)
        let base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("ZuozuoDiary", isDirectory: true)
        do { repository = try DiaryRepository(root: base) }
        catch { repository = nil; loadError = error.localizedDescription }
    }
    func load() async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        guard let repository else { loaded = true; return }
        do { data = try await repository.load(); loadError = nil; selectValidPet() }
        catch { loadError = "读取本地记录失败。原文件已保留，请重试或从完整备份恢复。\n" + error.localizedDescription }
        loaded = true
        if loadError == nil { await notifications.synchronize(data) }
    }
    func select(_ id: String) { selectedID = id; preferences.set(id, forKey: "selectedPet") }
    private func selectValidPet() { if !data.pets.contains(where: { $0.id == selectedID }) { select(data.pets.first?.id ?? "") } }
    func mutate(_ change: (inout DiaryData) throws -> Void) async throws {
        guard let repository else { throw DiaryError("本地存储不可用") }
        try require(loaded && loadError == nil && !busy, "请等待本地记录读取或当前操作完成，或先恢复本地记录")
        busy = true; defer { busy = false }
        var fresh = data
        try change(&fresh)
        try await repository.save(fresh)
        data = fresh; selectValidPet()
        await notifications.synchronize(fresh)
    }
    func savePet(_ pet: Pet) async throws {
        try await mutate { d in
            if let i = d.pets.firstIndex(where: { $0.id == pet.id }) { d.pets[i] = pet } else { d.pets.append(pet) }
        }
        select(pet.id)
    }
    func saveEntry(_ entry: Entry, remember: Bool = false, next: Date? = nil) async throws {
        try require(entry.date <= Date().addingTimeInterval(60), "这里记录已发生的事情，未来事项请用提醒")
        for (type, key) in [("驱虫", "产品"), ("就医", "就诊原因"), ("用药", "药品")] where entry.type == type {
            try require(!(entry.details[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "请填写" + key)
        }
        try await mutate { data in
            if let i = data.entries.firstIndex(where: { $0.id == entry.id }) { data.entries[i] = entry } else { data.entries.append(entry) }
            if remember && entry.type == "饮食" {
                for food in entry.foods {
                    var food = food; food.leftover = ""
                    if let i = data.presets.firstIndex(where: { $0.petId == entry.petId && $0.food.name == food.name && $0.food.category == food.category }) { data.presets[i].food = food }
                    else { var preset = Preset(); preset.petId = entry.petId; preset.food = food; data.presets.append(preset) }
                }
            }
            if let next {
                try require(next > Date(), "下次提醒应晚于当前时间")
                var reminder = Reminder(); reminder.petId = entry.petId; reminder.type = entry.type
                reminder.title = entry.title; reminder.due = DiaryDate.time(next); reminder.note = entry.note
                data.reminders.append(reminder)
            }
        }
    }
    func addPhoto(_ bytes: Data) async throws -> String {
        guard let repository else { throw DiaryError("本地存储不可用") }
        try require(bytes.count <= DiaryData.maxBytes, "选择的照片超过 16 MB，请先缩小后重试")
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { throw DiaryError("无法读取这张照片") }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1800] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options), let jpg = UIImage(cgImage: image).jpegData(compressionQuality: 0.88) else { throw DiaryError("照片转换失败") }
        return try await repository.addPhoto(jpg)
    }
    func restore(_ backup: PreparedBackup) async throws {
        guard let repository else { throw DiaryError("本地存储不可用") }
        try require(loaded && !busy, "请等待本地记录读取或当前操作完成")
        busy = true; defer { busy = false }
        data = try await repository.restore(data: backup.data, stagedPhotos: backup.photos)
        loadError = nil; selectValidPet(); backup.discard()
        notifications.resetHistory()
        await notifications.synchronize(data)
    }
    func photoURL(_ name: String) -> URL? {
        guard DiaryData.validPhotoName(name) else { return nil }
        return repository?.photos.appendingPathComponent(name)
    }
    func attempt(_ operation: () async throws -> Void) async {
        do { try await operation() } catch { message = error.localizedDescription }
    }
}
