import UserNotifications
import ZuozuoCore

@MainActor protocol NotificationClient: AnyObject {
    func pending() async -> [UNNotificationRequest]
    func authorized() async -> Bool
    func remove(_ identifiers: [String])
    func add(_ request: UNNotificationRequest) async throws
}

@MainActor final class SystemNotificationClient: NotificationClient {
    private let center = UNUserNotificationCenter.current()
    func pending() async -> [UNNotificationRequest] { await center.pendingNotificationRequests() }
    func authorized() async -> Bool { [.authorized, .provisional, .ephemeral].contains(await center.notificationSettings().authorizationStatus) }
    func remove(_ identifiers: [String]) { center.removePendingNotificationRequests(withIdentifiers: identifiers) }
    func add(_ request: UNNotificationRequest) async throws { try await center.add(request) }
}

@MainActor
final class NotificationService {
    private let center = UNUserNotificationCenter.current()
    private let client: any NotificationClient
    private let preferences: UserDefaults
    private let systemEnabled: Bool
    private var queued: DiaryData?
    private var syncing = false
    init(client: (any NotificationClient)? = nil, preferences: UserDefaults = .standard, systemEnabled: Bool = true) {
        self.client = client ?? SystemNotificationClient(); self.preferences = preferences
        self.systemEnabled = systemEnabled
    }
    func requestPermission() async throws -> Bool {
        guard systemEnabled else { return false }
        return try await center.requestAuthorization(options: [.alert, .sound, .badge])
    }
    func status() async -> UNAuthorizationStatus {
        guard systemEnabled else { return .notDetermined }
        return await center.notificationSettings().authorizationStatus
    }
    func resetHistory() { preferences.removeObject(forKey: "scheduledReminderOccurrences") }
    func synchronize(_ data: DiaryData) async {
        guard systemEnabled else { return }
        queued = data
        guard !syncing else { return }
        syncing = true; defer { syncing = false }
        // Reentrant callers replace the queued snapshot. Never apply two snapshots concurrently.
        while let snapshot = queued { queued = nil; await apply(snapshot) }
    }
    private func apply(_ data: DiaryData) async {
        let pending = await client.pending()
        let list = Array(data.reminders.filter { $0.status == "待办" }.sorted { $0.due < $1.due }.prefix(60))
        func identifier(_ r: Reminder) -> String { "diary-reminder-" + r.id + "@" + r.due }
        let wanted = Set(list.map(identifier))
        client.remove(pending.filter { $0.identifier.hasPrefix("diary-reminder-") && !wanted.contains($0.identifier) }.map(\.identifier))
        guard await client.authorized() else { return }
        let existing = Set(pending.map(\.identifier))
        let rememberedKey = "scheduledReminderOccurrences"
        var remembered = Set(preferences.stringArray(forKey: rememberedKey) ?? []).intersection(Set(data.reminders.map(identifier)))
        for reminder in list {
            guard let due = DiaryDate.parseTime(reminder.due) else { continue }
            let id = identifier(reminder)
            if existing.contains(id) { continue }
            if due <= Date() && (remembered.contains(id) || reminder.lastNotified == reminder.due) { continue }
            let content = UNMutableNotificationContent()
            content.title = "左左日记 · " + reminder.title
            content.body = (data.pets.first { $0.id == reminder.petId }?.name ?? "宠物") + "的照护事项，打开应用查看"
            content.sound = .default
            let date = max(due, Date().addingTimeInterval(5))
            let parts = DiaryDate.calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            let request = UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            do { try await client.add(request); remembered.insert(id) } catch { /* Permission/device state may change; retry unscheduled items on the next sync. */ }
        }
        preferences.set(Array(remembered), forKey: rememberedKey)
    }
    func test() async throws {
        guard try await requestPermission() else { throw DiaryError("通知未获允许，请到系统设置中开启") }
        let content = UNMutableNotificationContent(); content.title = "左左日记"; content.body = "测试通知已送达"; content.sound = .default
        try await center.add(UNNotificationRequest(identifier: "diary-test", content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
    }
}
