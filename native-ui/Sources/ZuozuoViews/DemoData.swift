#if DEBUG || targetEnvironment(simulator)
import Foundation
import ZuozuoCore

enum DemoData {
    static func make() -> DiaryData {
        var data = DiaryData()
        var pet = Pet(); pet.id = "demo-pet"; pet.name = "左左"; pet.breed = "中华田园猫"; pet.sex = "公"; pet.neutered = "已绝育"
        pet.birthday = DiaryDate.day(DiaryDate.adding(.month, -8, to: Date())); data.pets = [pet]
        var meal = Entry(); meal.petId = pet.id; meal.at = DiaryDate.time(Date().addingTimeInterval(-3600)); meal.note = "今天也有认真吃饭"
        var food = Food(); food.name = "鸡肉主粮"; food.amount = "35"; food.leftover = "3"; food.energy = "4000"
        meal.foods = [food]; data.entries.append(meal)
        var preset = Preset(); preset.petId = pet.id; preset.food = food; preset.food.leftover = ""; data.presets.append(preset)
        for offset in 0..<6 {
            var entry = Entry(); entry.petId = pet.id; entry.type = "体重"
            entry.at = DiaryDate.time(DiaryDate.adding(.day, -offset * 3, to: Date().addingTimeInterval(-7200)))
            entry.details["体重(kg)"] = String(format: "%.2f", 3.3 - Double(offset) * 0.05); data.entries.append(entry)
        }
        for offset in 1..<6 {
            var entry = Entry(); entry.petId = pet.id; entry.type = "体重"; entry.at = DiaryDate.time(DiaryDate.adding(.month, -offset, to: Date())); entry.details["体重(kg)"] = String(format: "%.2f", 3.2 - Double(offset) * 0.2); data.entries.append(entry)
        }
        var care = Entry(); care.petId = pet.id; care.type = "驱虫"; care.at = DiaryDate.time(Date().addingTimeInterval(-10800)); care.details = ["产品": "演示驱虫记录", "驱虫类型": "体外"]; data.entries.append(care)
        return data
    }
}
#endif
