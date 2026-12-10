import SwiftUI
import ZuozuoCore

struct PetEditor: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var pet: Pet
    @State private var error: String?
    @State private var saving = false
    private let original: Pet
    @State private var cancel = false
    init(pet: Pet = Pet()) { _pet = State(initialValue: pet); original = pet }
    var body: some View {
        NavigationStack {
            Form {
                Section("宠物资料") {
                    TextField("宠物名字", text: $pet.name).accessibilityIdentifier("pet-name")
                    Picker("种类", selection: $pet.species) { ForEach(["猫", "狗", "兔", "鸟", "其他"], id: \.self) { Text($0) } }
                    TextField("品种（可选）", text: $pet.breed)
                    Picker("性别", selection: $pet.sex) { ForEach(["未知", "公", "母"], id: \.self) { Text($0) } }
                    OptionalDateField(title: "生日（可估计）", text: $pet.birthday)
                    OptionalDateField(title: "到家日期", text: $pet.adopted)
                    Picker("绝育状态", selection: $pet.neutered) { ForEach(DiaryOptions.neutered, id: \.self) { Text($0) } }
                }
                Section("饮食资料") {
                    TextField("兽医确定的每日目标（kcal，可留空）", text: $pet.dailyKcal).keyboardType(.decimalPad)
                    Text("保留已有目标资料，报告不展示热量目标或差额；本应用不提供医疗诊断。").font(.caption).foregroundStyle(.secondary)
                }
                if let error { Section { Text(error).foregroundStyle(.red) } }
            }
            .navigationTitle(store.data.pets.contains { $0.id == pet.id } ? "编辑宠物" : "添加宠物").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { if pet != original { cancel = true } else { dismiss() } }.disabled(saving) }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { Task {
                    saving = true; defer { saving = false }
                    do { try await store.savePet(pet); dismiss() } catch { self.error = error.localizedDescription }
                } }.bold().disabled(saving).accessibilityIdentifier("save-pet") }
            }
            .interactiveDismissDisabled(pet != original || saving)
            .confirmationDialog("放弃本次修改？", isPresented: $cancel, titleVisibility: .visible) { Button("放弃修改", role: .destructive) { dismiss() }; Button("继续编辑", role: .cancel) {} }
        }
    }
}
