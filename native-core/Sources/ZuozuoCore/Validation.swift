import Foundation

public struct DiaryError: LocalizedError, Equatable {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

public func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw DiaryError(message) }
}

public enum Numbers {
    public static func parse(_ value: String, positive: Bool = true) throws -> Decimal {
        try require(value.range(of: #"\A[0-9]{1,9}(\.[0-9]{1,4})?\z"#, options: .regularExpression) != nil,
                    "请输入有效数字，最多 4 位小数")
        guard let number = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")) else { throw DiaryError("数字格式不正确") }
        try require(positive ? number > 0 : number >= 0, positive ? "数值必须大于零" : "数值不能小于零")
        return number
    }
    public static func text(_ value: Decimal, places: Int? = nil) -> String {
        var number = value
        if let places { var rounded = Decimal(); NSDecimalRound(&rounded, &number, places, .plain); number = rounded }
        return NSDecimalNumber(decimal: number).stringValue
    }
    public static func double(_ value: Decimal) -> Double { NSDecimalNumber(decimal: value).doubleValue }
}

extension Food {
    public func density() throws -> Decimal? {
        try require(DiaryOptions.energyUnits.contains(energyUnit), "不支持的热量单位")
        guard !energy.isEmpty else { return nil }
        let energy = try Numbers.parse(energy)
        try require(energy >= Decimal(string: "0.01")! && energy <= 100000, "包装热量须在 0.01–100000 之间")
        let divisor: Decimal
        switch energyUnit {
        case "kcal/kg": divisor = 1000
        case "kcal/100g": divisor = 100
        case "kJ/100g": divisor = Decimal(string: "418.4")!
        default:
            divisor = try Numbers.parse(portionGrams)
            try require(divisor >= Decimal(string: "0.1")! && divisor <= 10000, "每份净重须在 0.1–10000 克之间")
        }
        let result = energy / divisor
        try require(result <= 10, "每克热量超过 10 kcal，请核对包装热量与单位")
        return result
    }
    public func calories(intake: Bool) throws -> Decimal? {
        guard let density = try density(), ["克", "千克"].contains(unit), !intake || !leftover.isEmpty else { return nil }
        var quantity = try Numbers.parse(amount)
        if intake {
            let left = try Numbers.parse(leftover, positive: false)
            try require(left <= quantity, "剩余量不能超过投喂量")
            quantity -= left
        }
        return quantity * (unit == "千克" ? 1000 : 1) * density
    }
    public func validate() throws {
        try require(!name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.utf16.count <= 160, "请填写食物名称（过长的名称请缩短）")
        try require(DiaryOptions.categories.contains(category) && DiaryOptions.units.contains(unit), "不支持的食物分类或单位")
        let quantity = try Numbers.parse(amount)
        if !leftover.isEmpty { try require(Numbers.parse(leftover, positive: false) <= quantity, "剩余量不能超过投喂量") }
        try require(energy.utf16.count <= 20 && portionGrams.utf16.count <= 20, "包装热量或每份净重过长")
        if energyUnit == "kcal/份" && !portionGrams.isEmpty { _ = try Numbers.parse(portionGrams) }
        _ = try density()
    }
    public var calorieSummary: String {
        do {
            try validate()
            let eaten = leftover.isEmpty ? "已吃量未知" : "已吃 \(Numbers.text(try Numbers.parse(amount) - Numbers.parse(leftover, positive: false)))\(unit)"
            guard let offered = try calories(intake: false) else { return eaten + "；填写包装热量并使用克或千克可计算热量" }
            var text = "投喂 \(Numbers.text(offered, places: 2)) kcal；" + eaten
            if let intake = try calories(intake: true) { text += " · 摄入 \(Numbers.text(intake, places: 2)) kcal" }
            return text
        } catch { return error.localizedDescription }
    }
}

extension DiaryData {
    public static func validPhotoName(_ name: String) -> Bool {
        name.range(of: #"\A[A-Za-z0-9-]{1,80}\.jpg\z"#, options: .regularExpression) != nil
    }
    public func validate() throws {
        try require(format == "zuozuo-diary" && version == 1, "不是受支持的左左日记备份")
        try require(pets.count <= 100 && entries.count <= 100000 && reminders.count <= 10000 && presets.count <= 10000, "记录数量超过当前版本上限")
        var ids = Set<String>()
        func identifier(_ id: String) throws {
            try require(id.range(of: #"\A[A-Za-z0-9-]{1,80}\z"#, options: .regularExpression) != nil && ids.insert(id).inserted, "记录标识无效或重复")
        }
        func date(_ text: String, optional: Bool = false) throws {
            if optional && text.isEmpty { return }
            guard let date = DiaryDate.parseDay(text) else { throw DiaryError("日期格式应为 YYYY-MM-DD") }
            try require(DiaryDate.allowedDates.contains(date), "日期须在 1900–2100 年之间")
        }
        func time(_ text: String) throws {
            try require(DiaryDate.parseTime(text) != nil, "日期时间格式不正确")
            try date(String(text.prefix(10)))
        }
        for pet in pets {
            try identifier(pet.id)
            try require(!pet.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && pet.name.utf16.count <= 80, "请填写宠物名字（过长的名字请缩短）")
            try require(pet.species.utf16.count <= 40 && pet.breed.utf16.count <= 80 && pet.sex.utf16.count <= 20, "宠物资料内容过长")
            try date(pet.birthday, optional: true); try date(pet.adopted, optional: true)
            try require(DiaryOptions.neutered.contains(pet.neutered) && pet.dailyKcal.utf16.count <= 20, "绝育状态或热量目标无效")
            if !pet.dailyKcal.isEmpty {
                let target = try Numbers.parse(pet.dailyKcal)
                try require(target >= 10 && target <= 2000, "每日热量目标须在 10–2000 kcal 之间")
            }
        }
        let petIDs = Set(pets.map(\.id))
        for entry in entries {
            try identifier(entry.id)
            try require(petIDs.contains(entry.petId), "记录关联的宠物不存在")
            try require(DiaryOptions.types.contains(entry.type), "不支持的记录类型")
            try time(entry.at)
            try require(entry.note.utf16.count <= 10000 && entry.reminderId.utf16.count <= 160, "备注或提醒标识过长")
            try require(entry.details.count <= 30 && entry.photos.count <= 12 && entry.foods.count <= 30, "单条记录内容过多")
            for (key, value) in entry.details { try require(key.utf16.count <= 80 && value.utf16.count <= 10000, "记录字段过长") }
            try require(entry.photos.allSatisfy(Self.validPhotoName), "照片路径无效")
            if entry.type == "饮食" {
                try require(!entry.foods.isEmpty, "至少添加一种食物")
                for food in entry.foods { try food.validate() }
            }
            if entry.type == "体重" { _ = try Numbers.parse(entry.details["体重(kg)"] ?? "") }
            if let expense = entry.details["费用"], !expense.isEmpty {
                _ = try Numbers.parse(expense, positive: false)
                try require((expense.split(separator: ".").last?.count ?? 0) <= 2 || !expense.contains("."), "费用最多填写两位小数")
            }
        }
        for reminder in reminders {
            try identifier(reminder.id)
            try require(petIDs.contains(reminder.petId), "提醒关联的宠物不存在")
            try require(DiaryOptions.reminderTypes.contains(reminder.type) && DiaryOptions.repeats.contains(reminder.repeat) && ["待办", "已完成", "已跳过"].contains(reminder.status), "提醒选项无效")
            try require(!reminder.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && reminder.title.utf16.count <= 160 && reminder.note.utf16.count <= 10000 && reminder.lastNotified.utf16.count <= 80, "提醒内容无效或过长")
            try time(reminder.due)
        }
        for preset in presets {
            try identifier(preset.id)
            try require(petIDs.contains(preset.petId), "常用食物关联的宠物不存在")
            try preset.food.validate()
        }
    }
}
