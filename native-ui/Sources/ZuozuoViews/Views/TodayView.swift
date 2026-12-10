import SwiftUI
import ZuozuoCore

struct TodayView: View {
    @Environment(DiaryStore.self) private var store
    @State private var request: EntryRequest?
    private var today: [Entry] { let key = DiaryDate.day(Date()); return store.entries.filter { $0.at.hasPrefix(key) } }
    private func offeredText(_ entries: [Entry]) -> String {
        let foods = entries.filter { $0.type == "饮食" }.flatMap(\.foods).filter { $0.category != "饮水" }
        let known = foods.compactMap { try? $0.calories(intake: false) }
        guard !known.isEmpty else { return "暂无可计算数据" }
        return Numbers.text(known.reduce(0, +), places: 2) + " kcal" + (known.count < foods.count ? "（部分食物）" : "")
    }
    var body: some View {
        let today = self.today
        Group {
            if let error = store.loadError {
                ContentUnavailableView("本地记录读取失败", systemImage: "externaldrive.badge.exclamationmark", description: Text(error + "\n请在宠物页重试读取或从备份恢复。"))
            } else if store.pet == nil { EmptyPet() }
            else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Card {
                            HStack {
                                Label("已记录投喂", systemImage: "fork.knife").font(.subheadline)
                                Spacer()
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(offeredText(today)).font(.subheadline.weight(.medium)).foregroundStyle(Theme.green)
                                    Text("\(today.filter { $0.type == "饮食" }.count) 餐").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 88))], spacing: 12) {
                            ForEach(DiaryOptions.types, id: \.self) { type in
                                Button { request = EntryRequest(type: type, petID: store.petID) } label: {
                                    var e: Entry { var e = Entry(); e.type = type; return e }
                                    VStack(spacing: 8) { Image(systemName: e.symbol).font(.title3); Text(type).font(.subheadline) }.frame(maxWidth: .infinity).padding(.vertical, 14)
                                }.buttonStyle(.plain).foregroundStyle(Theme.green).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
                                .accessibilityIdentifier("quick-" + type)
                            }
                        }
                        if let last = store.entries.first(where: { $0.type == "饮食" }) {
                            Button("沿用上次饮食", systemImage: "arrow.clockwise") { request = EntryRequest(type: "饮食", petID: store.petID, copying: last) }.font(.subheadline)
                        }
                        Text("今天的记录").font(.title3.bold())
                        if today.isEmpty { Text("还没有记录，从第一餐开始。" ).foregroundStyle(.secondary).font(.subheadline) }
                        else { Timeline(entries: today) }
                    }.padding(20)
                }.background(Theme.background)
            }
        }
        .navigationTitle("今天")
        .toolbar { ToolbarItem(placement: .topBarLeading) { PetMenu() }; ToolbarItem(placement: .topBarTrailing) { Link(destination: DiaryOptions.source) { Image(systemName: "link").accessibilityLabel("1AliceLiu GitHub 官方免费下载") } } }
        .sheet(item: $request) { EntryEditor(entry: $0.entry) }
        .disabled(store.busy)
    }
}
