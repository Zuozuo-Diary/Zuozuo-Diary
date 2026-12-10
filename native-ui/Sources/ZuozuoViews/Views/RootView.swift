import SwiftUI
import ZuozuoCore

enum Theme {
    static let green = Color(red: 0.14, green: 0.39, blue: 0.32)
    static let background = Color(.systemGroupedBackground)
}

struct RootView: View {
    var capturePage: Int = -1
    @State private var selection = 0
    @Environment(DiaryStore.self) private var store
    var body: some View {
        @Bindable var store = store
        TabView(selection: $selection) {
            NavigationStack { TodayView() }.tabItem { Label("今天", systemImage: "sun.max") }.tag(0)
            NavigationStack { RecordsView() }.tabItem { Label("记录", systemImage: "clock.arrow.circlepath") }.tag(1)
            NavigationStack { ReportsView() }.tabItem { Label("报告", systemImage: "chart.xyaxis.line") }.tag(2)
            NavigationStack { PetsView() }.tabItem { Label("宠物", systemImage: "pawprint") }.tag(3)
        }
        .onChange(of: capturePage, initial: true) { _, page in
            if (0...3).contains(page) { selection = page }
        }
        .task(id: selection) {
            await Task.yield()
            if capturePage >= 0 { CaptureSession.page = Int32(selection) }
        }
        .disabled(!store.loaded || store.busy)
        .overlay { if !store.loaded { ZStack { Color(.systemBackground).ignoresSafeArea(); ProgressView("正在读取记录…") } } }
        .alert("左左日记", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
            Button("知道了", role: .cancel) { store.message = nil }
        } message: { Text(store.message ?? "") }
    }
}

struct PetMenu: View {
    @Environment(DiaryStore.self) private var store
    var body: some View {
        Menu {
            ForEach(store.data.pets) { pet in Button(pet.name, systemImage: pet.id == store.petID ? "checkmark" : "pawprint") { store.select(pet.id) } }
        } label: { Label(store.pet?.name ?? "左左日记", systemImage: "pawprint.fill").labelStyle(.titleAndIcon).font(.headline) }
        .accessibilityLabel("切换宠物，当前 " + (store.pet?.name ?? "暂无宠物"))
    }
}

struct EmptyPet: View {
    var body: some View {
        ContentUnavailableView {
            Label("开始记录陪伴", systemImage: "pawprint")
        } description: { Text("到「宠物」添加第一位小伙伴，或导入安卓的完整 ZIP 备份。") }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { content.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18)) }
}

struct EntryRequest: Identifiable {
    var entry: Entry
    var id: String { entry.id }
    init(type: String, petID: String, copying: Entry? = nil) {
        entry = Entry(); entry.petId = petID; entry.type = type
        if let copying { entry.foods = copying.foods.map { var f = $0; f.id = UUID(); f.leftover = ""; return f } }
        if type == "饮食" && entry.foods.isEmpty { entry.foods = [Food()] }
    }
    init(entry: Entry) { self.entry = entry }
}

struct Timeline: View {
    let entries: [Entry]
    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(entries) { entry in
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Image(systemName: entry.symbol).font(.caption).frame(width: 30, height: 30).background(Theme.green.opacity(0.1), in: Circle()).foregroundStyle(Theme.green)
                        Rectangle().fill(Theme.green.opacity(0.2)).frame(width: 1).frame(minHeight: 46)
                    }.accessibilityHidden(true)
                    NavigationLink { EntryDetail(id: entry.id) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(entry.at.replacingOccurrences(of: "T", with: " ").prefix(16)).font(.caption).foregroundStyle(.secondary)
                            Text(entry.type + " · " + entry.title).font(.body.weight(.medium)).foregroundStyle(.primary).multilineTextAlignment(.leading)
                            if !entry.note.isEmpty { Text(entry.note).font(.caption).lineLimit(2).foregroundStyle(.secondary) }
                            if !entry.photos.isEmpty { Label("\(entry.photos.count) 张照片", systemImage: "photo").font(.caption2).foregroundStyle(.secondary) }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 24)
                    }.buttonStyle(.plain)
                }.accessibilityElement(children: .contain)
            }
        }
    }
}

struct OptionalDateField: View {
    let title: String
    @Binding var text: String
    var body: some View {
        Toggle(title, isOn: Binding(get: { !text.isEmpty }, set: { text = $0 ? DiaryDate.day(Date()) : "" }))
        if !text.isEmpty {
            DatePicker(title, selection: Binding(get: { DiaryDate.parseDay(text) ?? Date() }, set: { text = DiaryDate.day($0) }), in: DiaryDate.allowedDates, displayedComponents: .date).labelsHidden()
        }
    }
}
