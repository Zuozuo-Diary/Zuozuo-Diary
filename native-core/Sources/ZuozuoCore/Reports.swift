import Foundation

public struct FoodTotal: Identifiable, Equatable {
    public let category: String
    public let name: String
    public let unit: String
    public var amount: Decimal
    public var id: String { category + "\u{0}" + name + "\u{0}" + unit }
}

public struct ReportSummary {
    public let start: Date
    public let end: Date
    public let through: Date
    public let entries: [Entry]
    public var health: [Entry] { entries.filter { $0.type != "饮食" && $0.type != "体重" } }
    public var expense: Decimal {
        entries.filter { ["就医", "用药"].contains($0.type) }.reduce(0) { $0 + ((try? Numbers.parse($1.details["费用"] ?? "", positive: false)) ?? 0) }
    }
    public var foodTotals: [FoodTotal] {
        var totals: [String: FoodTotal] = [:]
        for food in entries.filter({ $0.type == "饮食" }).flatMap(\.foods) {
            let unit = food.unit == "千克" ? "克" : food.unit
            let amount = ((try? Numbers.parse(food.amount)) ?? 0) * (food.unit == "千克" ? 1000 : 1)
            let total = FoodTotal(category: food.category, name: food.name, unit: unit, amount: amount)
            if totals[total.id] != nil { totals[total.id]!.amount += amount } else { totals[total.id] = total }
        }
        return totals.values.sorted { $0.id < $1.id }
    }
    public func count(_ type: String) -> Int { entries.filter { $0.type == type }.count }
    public func lines(costs: Bool, notes: Bool) -> [String] {
        var result = ["\(DiaryDate.day(start)) 至 \(DiaryDate.day(end))", "截至 \(DiaryDate.day(through))；未记录不代表没有发生。", "饮食投喂量"]
        result += foodTotals.map { "\($0.category) · \($0.name)：\(Numbers.text($0.amount))\($0.unit)" }
        if foodTotals.isEmpty { result.append("暂无饮食记录") }
        result.append("照护与健康")
        for type in ["驱虫", "就医", "用药", "状态"] { result.append("\(type) \(count(type)) 条") }
        if costs { result.append("已填写医疗费用 ¥ \(Numbers.text(expense, places: 2))") }
        result.append("记录时间线")
        for entry in entries {
            result.append("\(entry.at.replacingOccurrences(of: "T", with: " "))  \(entry.type) · \(entry.title)")
            for key in entry.details.keys.sorted() where costs || key != "费用" {
                if let value = entry.details[key], !value.isEmpty { result.append("\(key)：\(value)") }
            }
            for food in entry.foods where entry.type == "饮食" { result.append("\(food.name)：\(food.calorieSummary)") }
            if notes && !entry.note.isEmpty { result.append("备注：\(entry.note)") }
            if !entry.photos.isEmpty { result.append("附件照片 \(entry.photos.count) 张（在应用内查看）") }
        }
        return result
    }
}

public enum DiaryReports {
    public static func period(anchor: Date, monthly: Bool) -> DateInterval {
        DiaryDate.calendar.dateInterval(of: monthly ? .month : .weekOfYear, for: anchor)!
    }
    public static func summary(data: DiaryData, petID: String, anchor: Date, monthly: Bool, now: Date = Date()) -> ReportSummary {
        let interval = period(anchor: anchor, monthly: monthly)
        let end = DiaryDate.adding(.day, -1, to: interval.end)
        let through = min(end, DiaryDate.calendar.startOfDay(for: now))
        let startKey = DiaryDate.day(interval.start), throughKey = DiaryDate.day(through)
        let list = data.entries.filter {
            guard $0.petId == petID else { return false }
            let day = String($0.at.prefix(10))
            return day >= startKey && day <= throughKey
        }.sorted { $0.at == $1.at ? $0.id > $1.id : $0.at > $1.at }
        return ReportSummary(start: interval.start, end: end, through: through, entries: list)
    }
    public static func weights(data: DiaryData, petID: String, anchor: Date, yearly: Bool) -> [Entry] {
        let interval = DiaryDate.calendar.dateInterval(of: yearly ? .year : .month, for: anchor)!
        let start = DiaryDate.day(interval.start), end = DiaryDate.day(interval.end)
        return data.entries.filter { $0.petId == petID && $0.type == "体重" && String($0.at.prefix(10)) >= start && String($0.at.prefix(10)) < end }.sorted { $0.at < $1.at }
    }
    public static func filter(_ data: DiaryData, petID: String, type: String = "全部", query: String = "", from: Date? = nil, to: Date? = nil) -> [Entry] {
        let start = from.map(DiaryDate.day), end = to.map(DiaryDate.day)
        return data.entries.filter { entry in
            guard entry.petId == petID && (type == "全部" || entry.type == type) else { return false }
            let day = String(entry.at.prefix(10))
            guard (start == nil || day >= start!) && (end == nil || day <= end!) else { return false }
            if query.isEmpty { return true }
            let text = ([entry.title, entry.note] + Array(entry.details.values) + entry.foods.map(\.name)).joined(separator: " ")
            return text.localizedCaseInsensitiveContains(query)
        }.sorted { $0.at == $1.at ? $0.id > $1.id : $0.at > $1.at }
    }
}
