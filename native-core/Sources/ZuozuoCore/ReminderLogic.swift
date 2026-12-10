import Foundation

public enum ReminderLogic {
    public static func advance(_ reminder: inout Reminder, now: Date, status: String) throws {
        guard reminder.repeat != "不重复" else { reminder.status = status; return }
        guard var due = DiaryDate.parseTime(reminder.due) else { throw DiaryError("提醒日期无效") }
        let component: Calendar.Component
        switch reminder.repeat {
        case "每天": component = .day
        case "每周": component = .weekOfYear
        case "每月": component = .month
        default: throw DiaryError("提醒重复规则无效")
        }
        repeat { due = DiaryDate.adding(component, 1, to: due) } while due <= now
        reminder.due = DiaryDate.time(due)
        reminder.lastNotified = ""
    }
    @discardableResult
    public static func complete(data: inout DiaryData, id: String, expectedDue: String, now: Date = Date(), weight: String? = nil) throws -> Entry? {
        guard let index = data.reminders.firstIndex(where: { $0.id == id }) else { throw DiaryError("提醒不存在") }
        var reminder = data.reminders[index]
        guard reminder.status == "待办", reminder.due == expectedDue,
              let due = DiaryDate.parseTime(reminder.due), due <= now else { return nil }
        let occurrence = reminder.id + "@" + reminder.due
        guard !data.entries.contains(where: { $0.reminderId == occurrence }) else { return nil }
        var entry = Entry(); entry.petId = reminder.petId; entry.type = reminder.type
        entry.at = DiaryDate.time(now); entry.note = reminder.note; entry.reminderId = occurrence
        if reminder.type == "体重" {
            _ = try Numbers.parse(weight ?? "")
            entry.details["体重(kg)"] = weight!
        } else {
            entry.details[["驱虫": "产品", "用药": "药品", "就医": "就诊原因"][reminder.type] ?? "产品"] = reminder.title
        }
        try advance(&reminder, now: now, status: "已完成")
        data.entries.append(entry); data.reminders[index] = reminder
        return entry
    }
}
