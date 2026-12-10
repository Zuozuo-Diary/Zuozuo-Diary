import SwiftUI
import Charts
import ZuozuoCore

struct ReportsView: View {
    @Environment(DiaryStore.self) private var store
    @State private var month = Date()
    @State private var year = DiaryDate.calendar.component(.year, from: Date())
    @State private var monthly = true
    @State private var anchor = Date()
    @State private var includeCosts = true
    @State private var includeNotes = false
    @State private var pdf: ExportURL?
    @State private var generating = false
    private var yearDate: Date { DiaryDate.parseDay(String(format: "%04d-01-01", year))! }
    private var summary: ReportSummary { DiaryReports.summary(data: store.data, petID: store.petID, anchor: anchor, monthly: monthly) }
    var body: some View {
        let summary = self.summary
        Group {
            if store.pet == nil { EmptyPet() }
            else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("体重变化").font(.title3.bold())
                        Card {
                            VStack(spacing: 14) {
                                HStack {
                                    Picker("年份", selection: Binding(get: { DiaryDate.calendar.component(.year, from: month) }, set: { value in month = DiaryDate.calendar.date(from: DateComponents(year: value, month: DiaryDate.calendar.component(.month, from: month), day: 1))! })) {
                                        ForEach(1900...2100, id: \.self) { Text(String($0) + " 年").tag($0) }
                                    }
                                    Picker("月份", selection: Binding(get: { DiaryDate.calendar.component(.month, from: month) }, set: { value in month = DiaryDate.calendar.date(from: DateComponents(year: DiaryDate.calendar.component(.year, from: month), month: value, day: 1))! })) {
                                        ForEach(1...12, id: \.self) { Text("\($0) 月").tag($0) }
                                    }
                                }.pickerStyle(.menu)
                                WeightChart(entries: DiaryReports.weights(data: store.data, petID: store.petID, anchor: month, yearly: false), anchor: month, yearly: false)
                            }
                        }
                        Card {
                            VStack(spacing: 14) {
                                Picker("选择年份", selection: $year) { ForEach(1900...2100, id: \.self) { Text(String($0) + " 年全年").tag($0) } }.pickerStyle(.menu)
                                WeightChart(entries: DiaryReports.weights(data: store.data, petID: store.petID, anchor: yearDate, yearly: true), anchor: yearDate, yearly: true)
                            }
                        }
                        Card {
                            VStack(alignment: .leading, spacing: 18) {
                                Picker("报告周期", selection: $monthly) { Text("每周报告").tag(false); Text("每月报告").tag(true) }.pickerStyle(.segmented)
                                HStack {
                                    Button { move(-1) } label: { Image(systemName: "chevron.left").accessibilityLabel("上一期") }
                                    Spacer()
                                    DatePicker("选择日期", selection: $anchor, in: DiaryDate.allowedDates, displayedComponents: .date).labelsHidden().fixedSize()
                                    Spacer()
                                    Button { move(1) } label: { Image(systemName: "chevron.right").accessibilityLabel("下一期") }
                                }
                                Text("\(DiaryDate.day(summary.start)) — \(DiaryDate.day(summary.end)) · 截至今天").font(.caption).foregroundStyle(.secondary)
                                Divider()
                                Text("饮食汇总").font(.headline)
                                if summary.foodTotals.isEmpty { Text("这个周期暂无饮食记录").font(.subheadline).foregroundStyle(.secondary) }
                                ForEach(summary.foodTotals) { total in
                                    HStack(alignment: .firstTextBaseline) {
                                        VStack(alignment: .leading, spacing: 3) { Text(total.name); Text(total.category).font(.caption).foregroundStyle(.secondary) }
                                        Spacer(); Text(Numbers.text(total.amount) + total.unit).monospacedDigit()
                                    }.font(.subheadline)
                                }
                                NavigationLink { RecordsView(initialType: "饮食", initialFrom: DiaryDate.day(summary.start), initialTo: DiaryDate.day(summary.through)) } label: { Label("查看饮食记录", systemImage: "arrow.up.right") }.font(.subheadline)
                                Divider()
                                Text("照护与健康").font(.headline)
                                HStack {
                                    ForEach(["驱虫", "就医", "用药", "状态"], id: \.self) { type in
                                        NavigationLink { RecordsView(initialType: type, initialFrom: DiaryDate.day(summary.start), initialTo: DiaryDate.day(summary.through)) } label: {
                                            VStack(spacing: 5) { Text(type).font(.caption); Text("\(summary.count(type)) 条").font(.subheadline.weight(.medium)) }.frame(maxWidth: .infinity)
                                        }.buttonStyle(.plain)
                                    }
                                }.foregroundStyle(Theme.green)
                                Text("已填写医疗费用 ¥ \(Numbers.text(summary.expense, places: 2))").font(.subheadline)
                                Text("仅统计就医、用药中已填写的费用。").font(.caption).foregroundStyle(.secondary)
                                Divider()
                                Text("健康事件时间线").font(.headline)
                                if summary.health.isEmpty { Text("这个周期没有健康事件记录。").font(.subheadline).foregroundStyle(.secondary) }
                                else { Timeline(entries: summary.health) }
                            }
                        }
                        Card {
                            VStack(alignment: .leading, spacing: 12) {
                                Toggle("报告包含医疗费用", isOn: $includeCosts)
                                Toggle("报告包含个人备注", isOn: $includeNotes)
                                Button { preview() } label: {
                                    Label(generating ? "正在生成…" : "预览本期报告", systemImage: "doc.richtext").frame(maxWidth: .infinity)
                                }.buttonStyle(.borderedProminent).disabled(generating).accessibilityIdentifier("preview-report")
                            }.font(.subheadline)
                        }
                    }.padding(20)
                }.background(Theme.background)
            }
        }
        .navigationTitle("报告")
        .toolbar { ToolbarItem(placement: .topBarLeading) { PetMenu() } }
        .sheet(item: $pdf) { ReportPreview(url: $0.url) }
    }
    private func move(_ delta: Int) {
        let next = DiaryDate.adding(monthly ? .month : .weekOfYear, delta, to: anchor)
        if DiaryDate.allowedDates.contains(next) { anchor = next }
    }
    private func preview() {
        guard let pet = store.pet else { return }
        generating = true
        // One immutable snapshot creates both the preview and the exported file.
        let data = store.data, summary = summary, selectedMonth = month, selectedYear = yearDate, costs = includeCosts, notes = includeNotes
        Task { @MainActor in
            defer { generating = false }
            do {
                pdf = ExportURL(url: try ReportPDF.create(pet: pet, data: data, summary: summary, month: selectedMonth, year: selectedYear, costs: costs, notes: notes))
            } catch { store.message = error.localizedDescription }
        }
    }
}

struct WeightChart: View {
    let entries: [Entry]
    let anchor: Date
    let yearly: Bool
    private var interval: DateInterval { DiaryDate.calendar.dateInterval(of: yearly ? .year : .month, for: anchor)! }
    var body: some View {
        Chart {
            ForEach(entries) { entry in
                if let weight = try? Numbers.parse(entry.details["体重(kg)"] ?? "") {
                    LineMark(x: .value("日期", entry.date), y: .value("kg", Numbers.double(weight))).foregroundStyle(Theme.green).interpolationMethod(.linear)
                    PointMark(x: .value("日期", entry.date), y: .value("kg", Numbers.double(weight))).foregroundStyle(Theme.green).symbolSize(34)
                }
            }
        }
        .chartXScale(domain: interval.start...interval.end.addingTimeInterval(-1))
        .chartYAxisLabel("kg")
        .chartXAxis { AxisMarks(values: .stride(by: yearly ? .month : .day, count: yearly ? 3 : 7)) { value in AxisGridLine(); AxisValueLabel(format: yearly ? .dateTime.month(.defaultDigits) : .dateTime.day()) } }
        .frame(height: 175)
        .overlay { if entries.isEmpty { Text("暂无体重记录").font(.caption).foregroundStyle(.secondary) } }
        .accessibilityLabel(yearly ? "年度体重折线图" : "月度体重折线图")
        .accessibilityValue(entries.isEmpty ? "暂无体重记录" : "\(entries.count) 次称重")
    }
}
