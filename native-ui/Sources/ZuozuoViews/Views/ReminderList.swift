import SwiftUI
import ZuozuoCore

struct ReminderList: View {
    @Environment(DiaryStore.self) private var store
    @State private var weighing: Reminder?
    @State private var weight = ""
    private var list: [Reminder] { store.data.reminders.filter { $0.petId == store.petID && $0.status == "待办" }.sorted { $0.due < $1.due } }
    var body: some View {
        List {
            ForEach(list) { reminder in
                VStack(alignment: .leading, spacing: 10) {
                    Text(reminder.title).font(.headline)
                    Text(reminder.due.replacingOccurrences(of: "T", with: " ") + " · " + reminder.repeat).font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 24) {
                        Button("完成") {
                            if reminder.type == "体重" { weight = ""; weighing = reminder }
                            else { Task { await complete(reminder, weight: nil) } }
                        }.disabled((DiaryDate.parseTime(reminder.due) ?? .distantFuture) > Date())
                        Button("延后一天") { Task { await store.attempt { try await store.mutate { data in
                            guard let i = data.reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
                            data.reminders[i].due = DiaryDate.time(DiaryDate.adding(.day, 1, to: max(Date(), DiaryDate.parseTime(reminder.due) ?? Date())))
                            data.reminders[i].lastNotified = ""
                        } } } }
                        Button("跳过") { Task { await store.attempt { try await store.mutate { data in
                            guard let i = data.reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
                            try ReminderLogic.advance(&data.reminders[i], now: Date(), status: "已跳过")
                        } } } }
                    }.font(.subheadline).buttonStyle(.borderless)
                }.padding(.vertical, 6)
            }
        }
        .navigationTitle("已有照护提醒").navigationBarTitleDisplayMode(.inline)
        .overlay { if list.isEmpty { ContentUnavailableView("没有待办提醒", systemImage: "bell", description: Text("驱虫、就医记录可设置下次提醒；从安卓导入的已有提醒也会保留。")) } }
        .alert("填写实际称重", isPresented: Binding(get: { weighing != nil }, set: { if !$0 { weighing = nil } })) {
            TextField("体重（kg）", text: $weight).keyboardType(.decimalPad)
            Button("取消", role: .cancel) { weighing = nil }
            Button("完成") { guard let reminder = weighing else { return }; let value = weight; weighing = nil; Task { await complete(reminder, weight: value) } }
        } message: { Text("保存实际体重后才会完成本次称重提醒。") }
        .disabled(store.busy)
    }
    private func complete(_ reminder: Reminder, weight: String?) async {
        await store.attempt { try await store.mutate { data in _ = try ReminderLogic.complete(data: &data, id: reminder.id, expectedDue: reminder.due, weight: weight) } }
    }
}
