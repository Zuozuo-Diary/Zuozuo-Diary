import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import ZuozuoCore

struct PetsView: View {
    @Environment(DiaryStore.self) private var store
    @Environment(AppLock.self) private var lock
    @State private var editing: Pet?
    @State private var deleting = false
    @State private var importing = false
    @State private var preparing = false
    @State private var prepared: PreparedBackup?
    @State private var exported: ExportURL?
    @State private var notificationStatus = "正在检查"
    var body: some View {
        List {
            if let pet = store.pet {
                Section {
                    HStack(spacing: 16) {
                        Image("ZuozuoAvatar", bundle: .module).resizable().scaledToFill().frame(width: 62, height: 62).clipShape(Circle()).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(pet.name).font(.title2.bold())
                            Text([pet.species, pet.breed, pet.sex].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                            if !pet.birthday.isEmpty { Text("生日 " + pet.birthday).font(.caption).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        Button { editing = pet } label: { Image(systemName: "pencil").accessibilityLabel("编辑宠物") }.buttonStyle(.borderless).disabled(store.loadError != nil)
                    }.padding(.vertical, 6)
                }
            }
            Section("宠物档案") {
                if store.data.pets.count > 1 { Picker("当前宠物", selection: Binding(get: { store.petID }, set: { store.select($0) })) { ForEach(store.data.pets) { Text($0.name).tag($0.id) } } }
                Button { editing = Pet() } label: { Label("添加宠物", systemImage: "plus.circle") }.disabled(store.loadError != nil).accessibilityIdentifier("add-pet")
                if store.pet != nil {
                    NavigationLink { PresetList() } label: { Label("常用食物", systemImage: "bookmark") }
                    NavigationLink { ReminderList() } label: { Label("已有照护提醒", systemImage: "bell") }
                }
            }
            Section {
                Button { Task { await export() } } label: { Label("导出完整备份（含照片）", systemImage: "square.and.arrow.up") }.disabled(store.loadError != nil || preparing).accessibilityIdentifier("export-backup")
                Button { importing = true } label: { Label("从备份恢复", systemImage: "square.and.arrow.down") }.disabled(preparing).accessibilityIdentifier("restore-backup")
                if preparing { ProgressView("正在处理备份…") }
                if store.loadError != nil { Button("重新读取本地记录") { Task { await store.load() } } }
            } header: { Text("数据与备份") } footer: { Text("安卓和 iOS 共用完整 ZIP 格式，包含照片。恢复会替换现有数据。备份未加密，请妥善保管。") }
            Section("隐私与通知") {
                Toggle(isOn: Binding(get: { lock.enabled }, set: { value in Task { await lock.setEnabled(value) } })) { Label("使用设备认证解锁", systemImage: "lock.shield") }.disabled(lock.authenticating)
                if !lock.message.isEmpty { Text(lock.message).font(.caption).foregroundStyle(.secondary) }
                LabeledContent { Text(notificationStatus).font(.caption).foregroundStyle(.secondary) } label: { Label("通知权限", systemImage: "bell.badge") }
                Button("申请通知权限") { Task { await store.attempt { _ = try await store.notifications.requestPermission(); await store.notifications.synchronize(store.data); await checkNotifications() } } }
                Button("发送测试通知") { Task { await store.attempt { try await store.notifications.test(); store.message = "测试通知将在约 5 秒后发送，请返回桌面查看。" } } }
                Link(destination: URL(string: UIApplication.openSettingsURLString)!) { Label("打开系统设置", systemImage: "gear") }
            }
            Section("关于左左日记") {
                Button { NotificationCenter.default.post(name: Notification.Name("zuozuo.open.appfair"), object: nil) } label: { Label("App Fair", systemImage: "square.grid.2x2") }.accessibilityIdentifier("appfair-settings")
                Link(destination: DiaryOptions.source) { Label("1AliceLiu · GitHub 官方免费下载", systemImage: "link") }
                NavigationLink { AboutView() } label: { Label("关于、版权与第三方声明", systemImage: "info.circle") }
                LabeledContent("版本", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
            }
            if store.pet != nil { Section { Button("删除当前宠物与其全部记录", role: .destructive) { deleting = true }.disabled(store.loadError != nil) } }
        }
        .navigationTitle("宠物")
        .task { await checkNotifications() }
        .sheet(item: $editing) { PetEditor(pet: $0) }
        .sheet(item: $prepared, onDismiss: { prepared?.discard(); prepared = nil }) { backup in
            RestoreConfirmation(backup: backup)
        }
        .sheet(item: $exported) { export in BackupExportView(url: export.url) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.zip]) { result in
            switch result {
            case .success(let url):
                preparing = true
                Task { defer { preparing = false }; await store.attempt { prepared = try await store.backups.prepare(url: url) } }
            case .failure(let error): store.message = error.localizedDescription
            }
        }
        .confirmationDialog("删除 \(store.pet?.name ?? "宠物") 及其全部记录、常用食物和提醒？请先导出备份，此操作无法撤销。", isPresented: $deleting, titleVisibility: .visible) {
            Button("删除全部相关数据", role: .destructive) { let id = store.petID; Task { await store.attempt { try await store.mutate { data in data.pets.removeAll { $0.id == id }; data.entries.removeAll { $0.petId == id }; data.presets.removeAll { $0.petId == id }; data.reminders.removeAll { $0.petId == id } } } } }
        }
        .disabled(store.busy)
    }
    private func export() async {
        guard let repository = store.repository else { return }
        preparing = true; defer { preparing = false }
        await store.attempt { exported = ExportURL(url: try await store.backups.export(repository: repository)) }
    }
    private func checkNotifications() async {
        switch await store.notifications.status() {
        case .authorized, .provisional, .ephemeral: notificationStatus = "已允许"
        case .denied: notificationStatus = "未允许"
        default: notificationStatus = "尚未申请"
        }
    }
}

struct RestoreConfirmation: View {
    @Environment(DiaryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let backup: PreparedBackup
    @State private var error: String?
    @State private var restoring = false
    var body: some View {
        NavigationStack {
            Form {
                Section("备份已通过校验") {
                    LabeledContent("宠物", value: "\(backup.data.pets.count) 只")
                    LabeledContent("记录", value: "\(backup.data.entries.count) 条")
                    LabeledContent("照片", value: "\(backup.data.photoNames.count) 张")
                    LabeledContent("常用食物", value: "\(backup.data.presets.count) 项")
                    LabeledContent("提醒", value: "\(backup.data.reminders.count) 条")
                }
                Section { Text("恢复会替换本机现有的全部宠物和记录。请先确认已经另存当前数据的完整备份。").foregroundStyle(.red)
                    Button(restoring ? "正在恢复…" : "确认替换并恢复", role: .destructive) { Task {
                        restoring = true; defer { restoring = false }
                        do { try await store.restore(backup); dismiss() } catch { self.error = error.localizedDescription }
                    } }.disabled(restoring)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }.navigationTitle("恢复前确认").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("取消") { backup.discard(); dismiss() }.disabled(restoring) }
                .interactiveDismissDisabled(restoring)
                .onDisappear { if !restoring { backup.discard() } }
        }
    }
}

struct BackupExportView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Image(systemName: "checkmark.shield").font(.system(size: 48)).foregroundStyle(Theme.green)
                Text("完整备份已生成").font(.title2.bold())
                Text("包含全部宠物、记录、常用食物、提醒和照片。点保存并选择「存储到文件」，再复制一份到可靠位置。").foregroundStyle(.secondary)
                ShareLink(item: url) { Label("保存 / 分享 ZIP 备份", systemImage: "square.and.arrow.up") }.buttonStyle(.borderedProminent)
                Text("备份含私人数据且未加密，请不要上传到公开仓库。").font(.caption).foregroundStyle(.secondary)
            }.padding(28).navigationTitle("导出备份").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("关闭") { dismiss() } }
        }
    }
}

struct AboutView: View {
    var body: some View {
        List {
            Section("灵感来自左左") { Text("这个小应用来自我的小猫左左。我不喜欢用日历记录每件事，所以做了这个简洁、不收费的宠物照护记录工具。") }
            Section("版权与协作") { Text("© 2026 1AliceLiu 及各贡献者。按 GPL-2.0-or-later 开源，欢迎 fork、修改和 PR 协作。官方版本免费提供；再分发须遵守 GPL 的源码、版权和许可证要求。详见 GitHub 的 LICENSE.md。")
                Link("查看项目与授权说明", destination: URL(string: "https://github.com/Zuozuo-Diary/Zuozuo-Diary/blob/main/LICENSE.md")!)
            }
            Section("第三方组件") { Text("ZIPFoundation 用于完整 ZIP 备份。该组件单独采用 MIT 许可，不改变本项目自身的授权条款。")
                if let url = Bundle.module.url(forResource: "ZIPFoundation-LICENSE", withExtension: "txt"), let text = try? String(contentsOf: url, encoding: .utf8) { Text(text).font(.caption) }
            }
            Section("数据") { Text("无需账号，记录保存在本机，没有自动云同步。请主动导出完整 ZIP 备份。PDF 用于阅读，不能恢复记录。应用不提供医疗诊断。") }
        }.navigationTitle("关于").navigationBarTitleDisplayMode(.inline)
    }
}
