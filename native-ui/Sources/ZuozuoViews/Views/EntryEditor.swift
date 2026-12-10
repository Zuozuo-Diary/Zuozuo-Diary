import SwiftUI
import PhotosUI
import ImageIO
import ZuozuoCore

struct EntryEditor: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var entry: Entry
    private let original: Entry
    @State private var remember = false
    @State private var nextEnabled = false
    @State private var nextDate = DiaryDate.adding(.month, 1, to: Date())
    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var saving = false
    @State private var error: String?
    @State private var confirmCancel = false
    init(entry: Entry) { _entry = State(initialValue: entry); original = entry }
    private func field(_ key: String, fallback: String = "") -> Binding<String> {
        Binding(get: { entry.details[key] ?? fallback }, set: { entry.details[key] = $0 })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("宠物", selection: $entry.petId) { ForEach(store.data.pets) { Text($0.name).tag($0.id) } }
                    DatePicker(entry.type == "饮食" ? "投放时间" : "记录时间", selection: Binding(get: { entry.date }, set: { entry.at = DiaryDate.time($0) }), in: DiaryDate.allowedDates.lowerBound...Date())
                }
                if entry.type == "饮食" { foodSections }
                else { detailsSection }
                Section("备注") { TextField("备注（可选）", text: $entry.note, axis: .vertical).lineLimit(3...8).accessibilityIdentifier("entry-note") }
                Section("照片与检查单") {
                    if !entry.photos.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 12) {
                                ForEach(entry.photos, id: \.self) { name in
                                    VStack {
                                        PhotoThumbnail(name: name).frame(width: 80, height: 80).clipped().clipShape(RoundedRectangle(cornerRadius: 8))
                                        Button("移除", role: .destructive) { entry.photos.removeAll { $0 == name } }.font(.caption).buttonStyle(.borderless)
                                    }
                                }
                            }
                        }
                    }
                    PhotosPicker(selection: $selectedPhotos, maxSelectionCount: max(1, 12 - entry.photos.count), matching: .images) {
                        Label(importing ? "正在处理照片…" : "选择照片 / 检查单图片", systemImage: "photo.badge.plus")
                    }.disabled(importing || entry.photos.count >= 12).accessibilityIdentifier("select-photos")
                    Text("每条记录最多 12 张，照片仅保存在本机。").font(.caption).foregroundStyle(.secondary)
                }
                if let error { Section { Text(error).foregroundStyle(.red).font(.subheadline) } }
            }
            .navigationTitle((store.data.entries.contains { $0.id == entry.id } ? "编辑" : "记录") + entry.type)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { if entry != original || remember || nextEnabled { confirmCancel = true } else { dismiss() } }.disabled(importing || saving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "保存中…" : "保存") { Task { await save() } }.bold().disabled(importing || saving || store.busy).accessibilityIdentifier("save-entry")
                }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("收起键盘") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
            }
            .interactiveDismissDisabled(entry != original || saving || importing)
            .confirmationDialog("放弃本次修改？", isPresented: $confirmCancel, titleVisibility: .visible) { Button("放弃修改", role: .destructive) { dismiss() }; Button("继续编辑", role: .cancel) {} }
            .onChange(of: selectedPhotos) { _, selection in
                guard !selection.isEmpty else { return }
                importing = true
                Task {
                    defer { importing = false; selectedPhotos = [] }
                    do {
                        for item in selection.prefix(12 - entry.photos.count) {
                            guard let bytes = try await item.loadTransferable(type: Data.self) else { throw DiaryError("读取照片失败") }
                            entry.photos.append(try await store.addPhoto(bytes))
                        }
                    } catch { self.error = error.localizedDescription }
                }
            }
        }
    }
    private var foodSections: some View {
        Group {
            ForEach($entry.foods) { $food in
                let row = entry.foods.firstIndex { $0.id == food.id } ?? 0
                Section(food.name.isEmpty ? "食物" : food.name) {
                    FoodEditor(food: $food, row: row)
                    if entry.foods.count > 1 { Button("移除此食物", role: .destructive) { let id = food.id; entry.foods.removeAll { $0.id == id } }.buttonStyle(.borderless).accessibilityIdentifier("remove-food-\(row)") }
                }
            }
            Section {
                Button("添加一种食物", systemImage: "plus") { entry.foods.append(Food()) }.disabled(entry.foods.count >= 30).accessibilityIdentifier("add-food")
                Menu {
                    ForEach(store.data.presets.filter { $0.petId == entry.petId }) { preset in
                        Button(preset.food.name) {
                            var food = preset.food; food.id = UUID(); food.leftover = ""
                            if entry.foods.count == 1 && entry.foods[0].name.isEmpty { entry.foods = [] }
                            entry.foods.append(food)
                        }
                    }
                } label: { Label("从常用食物选择", systemImage: "bookmark") }.disabled(entry.foods.count >= 30 || !store.data.presets.contains { $0.petId == entry.petId })
                Toggle("保存为这只宠物的常用食物", isOn: $remember)
            } footer: { Text("同一餐共用投放时间；不同时投放请分条记录。已吃量由投喂量减去剩余量计算。") }
        }
    }
    private var detailsSection: some View {
        Section {
            switch entry.type {
            case "驱虫":
                Picker("驱虫类型", selection: field("驱虫类型", fallback: "体外")) { ForEach(["体内", "体外", "内外同驱"], id: \.self) { Text($0) } }
                TextField("产品", text: field("产品")); TextField("使用情况", text: field("使用情况"))
            case "就医":
                TextField("就诊原因", text: field("就诊原因")); TextField("医院（可选）", text: field("医院"))
                TextField("诊断（可选）", text: field("诊断"), axis: .vertical)
                TextField("医嘱（可选）", text: field("医嘱"), axis: .vertical)
                TextField("费用（可选）", text: field("费用")).keyboardType(.decimalPad)
            case "用药":
                TextField("药品", text: field("药品")); TextField("用量（按医嘱）", text: field("用量（按医嘱）"))
                TextField("费用（可选）", text: field("费用")).keyboardType(.decimalPad)
            case "体重": TextField("体重（kg）", text: field("体重(kg)")).keyboardType(.decimalPad).accessibilityIdentifier("weight-value")
            default:
                Picker("食欲", selection: field("食欲", fallback: "未观察")) { ForEach(["未观察", "正常", "减少", "增加", "不进食"], id: \.self) { Text($0) } }
                Picker("精神", selection: field("精神", fallback: "未观察")) { ForEach(["未观察", "正常", "活跃", "没精神"], id: \.self) { Text($0) } }
                Picker("排便", selection: field("排便", fallback: "未观察")) { ForEach(["未观察", "正常", "偏软", "稀便", "偏硬", "其他"], id: \.self) { Text($0) } }
            }
            if ["驱虫", "就医"].contains(entry.type) {
                Toggle(entry.type == "就医" ? "设置复诊提醒" : "设置下次驱虫提醒", isOn: $nextEnabled)
                if nextEnabled { DatePicker("下次时间", selection: $nextDate, in: Date()...DiaryDate.allowedDates.upperBound) }
            }
        }
    }
    private func save() async {
        saving = true; defer { saving = false }
        if entry.type == "驱虫" && entry.details["驱虫类型"] == nil { entry.details["驱虫类型"] = "体外" }
        if entry.type == "状态" { for key in ["食欲", "精神", "排便"] where entry.details[key] == nil { entry.details[key] = "未观察" } }
        do { try await store.saveEntry(entry, remember: remember, next: nextEnabled ? nextDate : nil); dismiss() }
        catch { self.error = error.localizedDescription }
    }
}

struct PhotoThumbnail: View {
    @Environment(DiaryStore.self) private var store
    let name: String
    var maxSize = 500
    @State private var image: UIImage?
    var body: some View {
        Group { if let image { Image(uiImage: image).resizable().scaledToFit() } else { Image(systemName: "photo").foregroundStyle(.secondary) } }
        .task(id: name) {
            guard let url = store.photoURL(name), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return }
            let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: maxSize] as CFDictionary
            if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options) { image = UIImage(cgImage: cg) }
        }
        .accessibilityLabel("记录附件照片")
    }
}
