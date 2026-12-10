import XCTest
@testable import ZuozuoCore

final class CoreTests: XCTestCase {
    func fixture() throws -> DiaryData {
        try DiaryData.decode(Data(contentsOf: Bundle.module.url(forResource: "android-v1", withExtension: "json", subdirectory: "Fixtures")!))
    }
    func day(_ s: String) -> Date { DiaryDate.parseDay(s)! }
    func time(_ s: String) -> Date { DiaryDate.parseTime(s)! }
    func testAndroidJSONRoundTripAndFlattenedPreset() throws {
        let original = try fixture(); let bytes = try original.encoded()
        XCTAssertEqual(try DiaryData.decode(bytes), original)
        let json = try JSONSerialization.jsonObject(with: bytes) as! [String: Any]
        let preset = (json["presets"] as! [[String: Any]])[0]
        XCTAssertEqual(preset["name"] as? String, "鸡肉主粮"); XCTAssertNil(preset["food"])
        XCTAssertEqual(preset["id"] as? String, "demo-preset")
        let entry = (json["entries"] as! [[String: Any]])[0]
        XCTAssertNil((entry["foods"] as! [[String: Any]])[0]["id"])
        XCTAssertEqual(original.entries[1].at, "2026-12-06T10:00:12.123456789")
        XCTAssertNotEqual(original.entries[1].date, .distantPast)
    }
    func testOldOptionalFields() throws {
        var json = try JSONSerialization.jsonObject(with: fixture().encoded()) as! [String: Any]
        var pets = json["pets"] as! [[String: Any]]; pets[0].removeValue(forKey: "neutered"); pets[0].removeValue(forKey: "dailyKcal"); json["pets"] = pets
        var presets = json["presets"] as! [[String: Any]]
        for key in ["energy", "energyUnit", "portionGrams"] { presets[0].removeValue(forKey: key) }; json["presets"] = presets
        let data = try DiaryData.decode(JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(data.pets[0].neutered, "未设置"); XCTAssertEqual(data.presets[0].food.energyUnit, "kcal/kg")
    }
    func testNumbersRejectUnsafeInputs() {
        for value in ["", "-1", "1e4", "1,5", "nan", "1.12345", "1000000000", " 1"] { XCTAssertThrowsError(try Numbers.parse(value)) }
        XCTAssertThrowsError(try Numbers.parse("0")); XCTAssertEqual(try Numbers.parse("0", positive: false), 0)
        XCTAssertEqual(try Numbers.parse("1.2300"), Decimal(string: "1.23"))
        XCTAssertThrowsError(try Numbers.parse("1\n"))
    }
    func testCaloriesAndUnknownLeftover() throws {
        var food = try fixture().entries[0].foods[0]
        XCTAssertEqual(try food.calories(intake: false), 120); XCTAssertEqual(try food.calories(intake: true), 108)
        food.leftover = ""; XCTAssertNil(try food.calories(intake: true))
        food.leftover = "0"; XCTAssertEqual(try food.calories(intake: true), 120)
        food.unit = "罐"; XCTAssertNil(try food.calories(intake: false))
    }
    func testEnergyConversionsAndBounds() throws {
        var food = try fixture().entries[0].foods[0]
        food.energyUnit = "kJ/100g"; food.energy = "1673.6"; XCTAssertEqual(try food.density(), 4)
        food.energyUnit = "kcal/份"; food.energy = "80"; food.portionGrams = "20"; XCTAssertEqual(try food.density(), 4)
        food.portionGrams = ""; XCTAssertThrowsError(try food.validate())
        food.energy = "2000"; food.portionGrams = "10"; XCTAssertThrowsError(try food.validate())
        food.energyUnit = "bad"; XCTAssertThrowsError(try food.validate())
    }
    func testKilogramAndLeftoverValidation() throws {
        var food = try fixture().entries[0].foods[0]; food.unit = "千克"; food.amount = "0.03"; food.leftover = "0.003"
        XCTAssertEqual(try food.calories(intake: true), 108)
        food.leftover = "0.04"; XCTAssertThrowsError(try food.validate())
    }
    func testDateValidation() {
        for text in ["2026-02-30", "2026-2-02", "2025-02-29", "2026-13-01"] { XCTAssertNil(DiaryDate.parseDay(text)) }
        for text in ["2026-12-06T25:00", "2026-12-06T09:61", "garbage", "2026-12-06T09:00Z"] { XCTAssertNil(DiaryDate.parseTime(text)) }
        XCTAssertNotNil(DiaryDate.parseDay("2024-02-29"))
        XCTAssertNotNil(DiaryDate.parseTime("2026-12-06T09:00:00.123456789"))
    }
    func testInvalidIDsAndReferences() throws {
        var data = try fixture(); data.entries[0].id = data.pets[0].id; XCTAssertThrowsError(try data.validate())
        data = try fixture(); data.entries[0].petId = "missing"; XCTAssertThrowsError(try data.validate())
        data = try fixture(); data.pets[0].id = "../escape"; XCTAssertThrowsError(try data.validate())
        data = try fixture(); data.version = 2; XCTAssertThrowsError(try data.validate())
    }
    func testPhotosAndExpenses() throws {
        var data = try fixture(); data.entries[0].photos = ["../photo.jpg"]; XCTAssertThrowsError(try data.validate())
        data = try fixture(); data.entries[0].details["费用"] = "1.234"; XCTAssertThrowsError(try data.validate())
        data.entries[0].details["费用"] = "0.00"; XCTAssertNoThrow(try data.validate())
        XCTAssertFalse(DiaryData.validPhotoName("photos/a.jpg")); XCTAssertTrue(DiaryData.validPhotoName("a-123.jpg"))
        XCTAssertFalse(DiaryData.validPhotoName("a.jpg\n"))
    }
    func testUTF16LimitsMatchAndroid() throws {
        var data = try fixture(); data.pets[0].name = String(repeating: "🐱", count: 41)
        XCTAssertThrowsError(try data.validate())
        data.pets[0].name = String(repeating: "🐱", count: 40); XCTAssertNoThrow(try data.validate())
        data.pets[0].id += "\n"; XCTAssertThrowsError(try data.validate())
    }
    func testMondayWeekAndMonthBoundaries() throws {
        let data = try fixture()
        let weekly = DiaryReports.summary(data: data, petID: "demo-pet", anchor: day("2026-12-06"), monthly: false, now: day("2026-12-10"))
        XCTAssertEqual(DiaryDate.day(weekly.start), "2026-11-30"); XCTAssertEqual(DiaryDate.day(weekly.end), "2026-12-06")
        let monthly = DiaryReports.summary(data: data, petID: "demo-pet", anchor: day("2026-12-31"), monthly: true, now: day("2026-12-05"))
        XCTAssertTrue(monthly.entries.isEmpty); XCTAssertEqual(DiaryDate.day(monthly.through), "2026-12-05")
    }
    func testFoodTotalsKeepUnitsAndNamesSeparate() throws {
        var data = try fixture(); var entry = data.entries[0]; entry.id = "meal-two"
        var food = entry.foods[0]; food.unit = "千克"; food.amount = "0.02"; food.leftover = ""; entry.foods = [food]
        food.unit = "袋"; food.amount = "1"; entry.foods.append(food)
        food.name = "另一种粮"; food.unit = "克"; food.amount = "8"; entry.foods.append(food); data.entries.append(entry)
        let summary = DiaryReports.summary(data: data, petID: "demo-pet", anchor: day("2026-12-06"), monthly: true, now: day("2026-12-10"))
        XCTAssertEqual(summary.foodTotals.count, 3)
        XCTAssertEqual(summary.foodTotals.first { $0.name == "鸡肉主粮" && $0.unit == "克" }?.amount, 50)
        XCTAssertEqual(summary.foodTotals.first { $0.unit == "袋" }?.amount, 1)
    }
    func testFilterInclusiveDatesAndPets() throws {
        let data = try fixture()
        XCTAssertEqual(DiaryReports.filter(data, petID: "demo-pet", query: "鸡肉", from: day("2026-12-06"), to: day("2026-12-06")).count, 1)
        XCTAssertTrue(DiaryReports.filter(data, petID: "other").isEmpty)
        XCTAssertTrue(DiaryReports.filter(data, petID: "demo-pet", to: day("2026-12-05")).isEmpty)
        XCTAssertEqual(DiaryReports.filter(data, petID: "demo-pet", type: "体重").count, 1)
    }
    func testSingleWeightIsNotInventedTrend() throws {
        let data = try fixture()
        XCTAssertEqual(DiaryReports.weights(data: data, petID: "demo-pet", anchor: day("2026-12-01"), yearly: false).count, 1)
        XCTAssertTrue(DiaryReports.weights(data: data, petID: "demo-pet", anchor: day("2026-11-01"), yearly: false).isEmpty)
    }
    func testReportPrivacyToggles() throws {
        var data = try fixture(); var e = Entry(); e.id = "visit"; e.petId = "demo-pet"; e.type = "就医"; e.at = "2026-12-06T12:00"; e.details = ["就诊原因": "复查", "费用": "25.5"]; e.note = "private-note"; data.entries.append(e)
        let summary = DiaryReports.summary(data: data, petID: "demo-pet", anchor: day("2026-12-06"), monthly: true, now: day("2026-12-10"))
        let hidden = summary.lines(costs: false, notes: false).joined(); XCTAssertFalse(hidden.contains("费用")); XCTAssertFalse(hidden.contains("private-note"))
        XCTAssertEqual(summary.expense, Decimal(string: "25.5")); XCTAssertTrue(summary.lines(costs: true, notes: true).joined().contains("private-note"))
    }
    func testWeightReminderNeedsRealWeightAndIsIdempotent() throws {
        var data = try fixture(); let due = data.reminders[0].due; let now = time("2026-12-13T10:00")
        XCTAssertThrowsError(try ReminderLogic.complete(data: &data, id: "demo-reminder", expectedDue: due, now: now))
        XCTAssertEqual(data.entries.count, 2)
        XCTAssertNotNil(try ReminderLogic.complete(data: &data, id: "demo-reminder", expectedDue: due, now: now, weight: "3.3"))
        XCTAssertNil(try ReminderLogic.complete(data: &data, id: "demo-reminder", expectedDue: due, now: now, weight: "3.3"))
        XCTAssertEqual(data.entries.count, 3); XCTAssertEqual(data.reminders[0].due, "2026-12-20T09:00")
    }
    func testFutureReminderCannotCompleteAndSkipAddsNoRecord() throws {
        var data = try fixture(); let due = data.reminders[0].due
        XCTAssertNil(try ReminderLogic.complete(data: &data, id: "demo-reminder", expectedDue: due, now: time("2026-12-12T10:00"), weight: "3.3"))
        try ReminderLogic.advance(&data.reminders[0], now: time("2026-12-20T10:00"), status: "已跳过")
        XCTAssertEqual(data.reminders[0].due, "2026-12-27T09:00"); XCTAssertEqual(data.entries.count, 2)
    }
    func testJanuaryMonthlyRecurrence() throws {
        var reminder = Reminder(); reminder.due = "2026-01-31T09:00"; reminder.repeat = "每月"
        try ReminderLogic.advance(&reminder, now: time("2026-01-31T10:00"), status: "已完成")
        XCTAssertEqual(reminder.due, "2026-02-28T09:00")
    }
}
