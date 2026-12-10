import SwiftUI
import ZuozuoCore

struct PresetList: View {
    @Environment(DiaryStore.self) private var store
    @State private var editing: Preset?
    @State private var deleting: Preset?
    var body: some View {
        List {
            ForEach(store.data.presets.filter { $0.petId == store.petID }) { preset in
                Button { editing = preset } label: {
                    VStack(alignment: .leading, spacing: 5) { Text(preset.food.name).foregroundStyle(.primary); Text(preset.food.category + " · " + preset.food.amount + preset.food.unit).font(.caption).foregroundStyle(.secondary) }
                }.swipeActions { Button("删除", role: .destructive) { deleting = preset } }
            }
        }.navigationTitle("常用食物").navigationBarTitleDisplayMode(.inline)
            .overlay { if !store.data.presets.contains(where: { $0.petId == store.petID }) { ContentUnavailableView("还没有常用食物", systemImage: "bookmark", description: Text("新增食物，或在保存饮食时勾选「保存为常用食物」。")) } }
            .toolbar { Button("添加", systemImage: "plus") { var p = Preset(); p.petId = store.petID; editing = p } }
            .sheet(item: $editing) { PresetEditor(preset: $0) }
            .confirmationDialog("删除这个常用食物？历史记录不受影响。", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
                Button("删除", role: .destructive) { guard let id = deleting?.id else { return }; Task { await store.attempt { try await store.mutate { $0.presets.removeAll { $0.id == id } } }; deleting = nil } }
            }
    }
}

struct PresetEditor: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var preset: Preset
    @State private var error: String?
    @State private var saving = false
    init(preset: Preset) { _preset = State(initialValue: preset) }
    var body: some View {
        NavigationStack {
            Form { Section { FoodEditor(food: $preset.food) }; if let error { Text(error).foregroundStyle(.red) } }
                .navigationTitle("常用食物").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() }.disabled(saving) }
                    ToolbarItem(placement: .confirmationAction) { Button("保存") { Task {
                        saving = true; defer { saving = false }; preset.food.leftover = ""
                        do { try await store.mutate { data in if let i = data.presets.firstIndex(where: { $0.id == preset.id }) { data.presets[i] = preset } else { data.presets.append(preset) } }; dismiss() } catch { self.error = error.localizedDescription }
                    } }.disabled(saving) }
                }.interactiveDismissDisabled(saving)
        }
    }
}
