import SwiftUI
import ZuozuoCore

struct EntryDetail: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var request: EntryRequest?
    @State private var deleting = false
    var body: some View {
        Group {
            if let entry = store.data.entries.first(where: { $0.id == id }) {
                List {
                    Section { Text(entry.title).font(.headline); Text(entry.at.replacingOccurrences(of: "T", with: " ")).foregroundStyle(.secondary) }
                    ForEach(entry.foods.indices, id: \.self) { index in
                        let food = entry.foods[index]
                        Section(food.name) {
                            LabeledContent("分类", value: food.category)
                            LabeledContent("投喂量", value: food.amount + food.unit)
                            LabeledContent("剩余量", value: food.leftover.isEmpty ? "未记录" : food.leftover + food.unit)
                            if !food.energy.isEmpty { LabeledContent("包装热量", value: food.energy + " " + food.energyUnit) }
                            Text(food.calorieSummary).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if !entry.details.isEmpty { Section("记录内容") { ForEach(entry.details.keys.sorted(), id: \.self) { key in if let value = entry.details[key], !value.isEmpty { LabeledContent(key, value: value) } } } }
                    if !entry.note.isEmpty { Section("备注") { Text(entry.note) } }
                    if !entry.photos.isEmpty { Section("照片与检查单") { ForEach(entry.photos, id: \.self) { PhotoThumbnail(name: $0, maxSize: 1800).frame(maxWidth: .infinity).frame(minHeight: 180) } } }
                    Section { Button("删除记录", role: .destructive) { deleting = true } }
                }
                .navigationTitle(entry.type + "详情")
                .toolbar { Button("编辑") { request = EntryRequest(entry: entry) } }
            } else { ContentUnavailableView("记录已移除", systemImage: "note.text") }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $request) { EntryEditor(entry: $0.entry) }
        .confirmationDialog("删除这条记录？此操作无法撤销。", isPresented: $deleting, titleVisibility: .visible) {
            Button("删除记录", role: .destructive) { Task { await store.attempt { try await store.mutate { $0.entries.removeAll { $0.id == id } }; dismiss() } } }
        }
        .disabled(store.busy)
    }
}
