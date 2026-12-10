import Foundation

public enum DiaryOptions {
    public static let types = ["饮食", "驱虫", "就医", "用药", "体重", "状态"]
    public static let units = ["克", "千克", "毫升", "袋", "罐", "个"]
    public static let categories = ["主粮", "湿粮", "零食", "饮水", "其他"]
    public static let energyUnits = ["kcal/kg", "kcal/100g", "kJ/100g", "kcal/份"]
    public static let repeats = ["不重复", "每天", "每周", "每月"]
    public static let reminderTypes = ["驱虫", "就医", "用药", "体重"]
    public static let neutered = ["未设置", "已绝育", "未绝育"]
    public static let source = URL(string: "https://github.com/Zuozuo-Diary/Zuozuo-Diary")!
}

public struct Pet: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID().uuidString
    public var name = ""
    public var species = "猫"
    public var breed = ""
    public var sex = "未知"
    public var birthday = ""
    public var adopted = ""
    public var neutered = "未设置"
    public var dailyKcal = ""
    public init() {}
    enum CodingKeys: String, CodingKey { case id, name, species, breed, sex, birthday, adopted, neutered, dailyKcal }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        species = try c.decode(String.self, forKey: .species)
        breed = try c.decode(String.self, forKey: .breed)
        sex = try c.decode(String.self, forKey: .sex)
        birthday = try c.decode(String.self, forKey: .birthday)
        adopted = try c.decode(String.self, forKey: .adopted)
        neutered = try c.decodeIfPresent(String.self, forKey: .neutered) ?? "未设置"
        dailyKcal = try c.decodeIfPresent(String.self, forKey: .dailyKcal) ?? ""
    }
}

public struct Food: Codable, Equatable, Identifiable, Sendable {
    // Editor identity is deliberately excluded from Android's JSON schema and semantic equality.
    public var id = UUID()
    public var name = ""
    public var category = "主粮"
    public var unit = "克"
    public var amount = ""
    public var leftover = ""
    public var energy = ""
    public var energyUnit = "kcal/kg"
    public var portionGrams = ""
    public init() {}
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.category == rhs.category && lhs.unit == rhs.unit && lhs.amount == rhs.amount && lhs.leftover == rhs.leftover && lhs.energy == rhs.energy && lhs.energyUnit == rhs.energyUnit && lhs.portionGrams == rhs.portionGrams
    }
    enum CodingKeys: String, CodingKey { case name, category, unit, amount, leftover, energy, energyUnit, portionGrams }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        category = try c.decode(String.self, forKey: .category)
        unit = try c.decode(String.self, forKey: .unit)
        amount = try c.decode(String.self, forKey: .amount)
        leftover = try c.decode(String.self, forKey: .leftover)
        energy = try c.decodeIfPresent(String.self, forKey: .energy) ?? ""
        energyUnit = try c.decodeIfPresent(String.self, forKey: .energyUnit) ?? "kcal/kg"
        portionGrams = try c.decodeIfPresent(String.self, forKey: .portionGrams) ?? ""
    }
}

public struct Entry: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID().uuidString
    public var petId = ""
    public var type = "饮食"
    public var at = DiaryDate.time(Date())
    public var note = ""
    public var reminderId = ""
    public var details: [String: String] = [:]
    public var foods: [Food] = []
    public var photos: [String] = []
    public init() {}
    public var date: Date { DiaryDate.parseTime(at) ?? .distantPast }
    public var title: String {
        if type == "饮食" { return foods.map { "\($0.name) \($0.amount)\($0.unit)" }.joined(separator: "、") }
        if type == "体重" { return (details["体重(kg)"] ?? "") + " kg" }
        let key = ["驱虫": "产品", "用药": "药品", "就医": "就诊原因", "状态": "食欲"][type] ?? ""
        let value = details[key] ?? ""
        return value.isEmpty ? type + "记录" : value
    }
    public var symbol: String {
        ["饮食": "fork.knife", "驱虫": "shield.lefthalf.filled", "就医": "cross.case", "用药": "pills", "体重": "scalemass", "状态": "heart.text.square"][type] ?? "note.text"
    }
}

public struct Reminder: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID().uuidString
    public var petId = ""
    public var type = "驱虫"
    public var title = ""
    public var due = ""
    public var `repeat` = "不重复"
    public var status = "待办"
    public var note = ""
    public var lastNotified = ""
    public init() {}
}

// Android presets are flattened Food objects with id and petId at the same level.
public struct Preset: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID().uuidString
    public var petId = ""
    public var food = Food()
    public init() {}
    enum CodingKeys: String, CodingKey { case id, petId }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        petId = try c.decode(String.self, forKey: .petId)
        food = try Food(from: decoder)
    }
    public func encode(to encoder: Encoder) throws {
        try food.encode(to: encoder)
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(petId, forKey: .petId)
    }
}

public struct DiaryData: Codable, Equatable, Sendable {
    public var format = "zuozuo-diary"
    public var version = 1
    public var pets: [Pet] = []
    public var entries: [Entry] = []
    public var reminders: [Reminder] = []
    public var presets: [Preset] = []
    public init() {}
    public var photoNames: Set<String> { Set(entries.flatMap(\.photos)) }
    public static let maxBytes = 16 * 1024 * 1024
    public static func decode(_ bytes: Data) throws -> Self {
        try require(bytes.count <= maxBytes, "记录数据超过 16 MB 上限")
        let data = try JSONDecoder().decode(Self.self, from: bytes)
        try data.validate()
        return data
    }
    public func encoded() throws -> Data {
        try validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let bytes = try encoder.encode(self)
        try require(bytes.count <= Self.maxBytes, "记录数据超过 16 MB 上限，请先导出备份")
        return bytes
    }
}

public enum DiaryDate {
    public static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }
    public static func day(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    public static func time(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return day(date) + String(format: "T%02d:%02d", c.hour!, c.minute!)
    }
    public static func parseDay(_ text: String) -> Date? {
        guard text.range(of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z"#, options: .regularExpression) != nil else { return nil }
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, parts[0] > 0,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])), day(date) == text else { return nil }
        return date
    }
    public static func parseTime(_ text: String) -> Date? {
        guard text.range(of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2}(\.[0-9]{1,9})?)?\z"#, options: .regularExpression) != nil,
              let day = parseDay(String(text.prefix(10))) else { return nil }
        let parts = text.dropFirst(11).split(separator: ":")
        guard let hour = Int(parts[0]), let minute = Int(parts[1]), hour < 24, minute < 60 else { return nil }
        let second = parts.count > 2 ? Int(parts[2].split(separator: ".")[0])! : 0
        guard second < 60 else { return nil }
        // JSON timestamps are local wall-clock values, as on Android. Preserve their text across timezone changes.
        return calendar.date(bySettingHour: hour, minute: minute, second: second, of: day)
    }
    public static func adding(_ component: Calendar.Component, _ value: Int, to date: Date) -> Date {
        calendar.date(byAdding: component, value: value, to: date) ?? date
    }
    public static var allowedDates: ClosedRange<Date> {
        parseDay("1900-01-01")!...parseDay("2100-12-31")!
    }
}
