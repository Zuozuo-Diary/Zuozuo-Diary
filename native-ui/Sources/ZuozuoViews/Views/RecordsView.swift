import SwiftUI
import ZuozuoCore

struct RecordsView: View {
    @Environment(DiaryStore.self) private var store
    @State private var type = "全部"
    @State private var query = ""
    @State private var showFilters = false
    @State private var from = ""
    @State private var to = ""
    @State private var request: EntryRequest?
    @State private var configured = false
    var initialType = "全部"
    var initialFrom = ""
    var initialTo = ""
    private var entries: [Entry] {
        DiaryReports.filter(store.data, petID: store.petID, type: type, query: query, from: DiaryDate.parseDay(from), to: DiaryDate.parseDay(to))
    }
    var body: some View {
        let entries = self.entries
        Group {
            if store.pet == nil { EmptyPet() }
            else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Card {
                            VStack(spacing: 10) {
                                HStack {
                                    Picker("记录类型", selection: $type) { ForEach(["全部"] + DiaryOptions.types, id: \.self) { Text($0) } }.pickerStyle(.menu)
                                    Spacer()
                                    Button { showFilters.toggle() } label: { Label("筛选", systemImage: "line.3.horizontal.decrease.circle") }.font(.subheadline)
                                    if type != "全部" || !query.isEmpty || !from.isEmpty || !to.isEmpty {
                                        Button("清除") { type = "全部"; query = ""; from = ""; to = "" }.font(.subheadline)
                                    }
                                }
                                TextField("搜索食物、医院、备注…", text: $query).textFieldStyle(.roundedBorder).submitLabel(.search).accessibilityIdentifier("record-search")
                                if showFilters {
                                    HStack(alignment: .top, spacing: 16) {
                                        VStack { OptionalDateField(title: "起始日期", text: $from) }
                                        VStack { OptionalDateField(title: "结束日期", text: $to) }
                                    }.font(.caption)
                                    if let start = DiaryDate.parseDay(from), let end = DiaryDate.parseDay(to), start > end { Text("起始日期应早于结束日期").foregroundStyle(.red).font(.caption) }
                                }
                            }
                        }
                        Text("\(entries.count) 条记录").font(.caption).foregroundStyle(.secondary)
                        if entries.isEmpty { ContentUnavailableView("暂无符合条件的记录", systemImage: "clock", description: Text("调整筛选条件，或用右上角添加记录。")) }
                        else { Timeline(entries: entries) }
                    }.padding(20)
                }.background(Theme.background)
            }
        }
        .navigationTitle("记录")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { PetMenu() }
            ToolbarItem(placement: .topBarTrailing) {
                Menu { ForEach(DiaryOptions.types, id: \.self) { type in Button(type) { request = EntryRequest(type: type, petID: store.petID) } } } label: { Image(systemName: "plus").accessibilityLabel("新增记录") }.disabled(store.pet == nil || store.loadError != nil)
            }
        }
        .sheet(item: $request) { EntryEditor(entry: $0.entry) }
        .onAppear { if !configured { type = initialType; from = initialFrom; to = initialTo; configured = true } }
        .disabled(store.busy)
    }
}
