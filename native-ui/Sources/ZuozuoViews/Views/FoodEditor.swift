import SwiftUI
import ZuozuoCore

struct FoodEditor: View {
    @Binding var food: Food
    var row = 0
    var body: some View {
        TextField("食物名称 / 品牌", text: $food.name).accessibilityIdentifier("food-name-\(row)")
        Picker("分类", selection: $food.category) { ForEach(DiaryOptions.categories, id: \.self) { Text($0) } }
        HStack {
            TextField("投喂量", text: $food.amount).keyboardType(.decimalPad).accessibilityIdentifier("food-amount-\(row)")
            Picker("单位", selection: $food.unit) { ForEach(DiaryOptions.units, id: \.self) { Text($0) } }.labelsHidden()
        }
        HStack {
            TextField("剩余量（可选）", text: $food.leftover).keyboardType(.decimalPad)
            Button("吃完") { food.leftover = "0" }.font(.subheadline).buttonStyle(.borderless)
        }
        DisclosureGroup("包装热量（可选）") {
            TextField("包装热量", text: $food.energy).keyboardType(.decimalPad)
            Picker("热量单位", selection: $food.energyUnit) { ForEach(DiaryOptions.energyUnits, id: \.self) { Text($0) } }
            if food.energyUnit == "kcal/份" { TextField("每份净重（克）", text: $food.portionGrams).keyboardType(.decimalPad) }
            Text("按手中包装填写；罐、袋等投喂量需改用实际克数才能计算热量。").font(.caption).foregroundStyle(.secondary)
        }
        if !food.amount.isEmpty { Text(food.calorieSummary).font(.caption).foregroundStyle(.secondary) }
    }
}
