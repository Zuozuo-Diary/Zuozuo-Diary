# 隐私说明 / Privacy disclosure

更新：2026-12-10。适用范围：本仓库的 Day / 原生 iOS 版左左日记。App Fair 模块已接入，当前仍在测试和上架准备中，尚未正式发行。

## 简体中文

- **记录与照片**：宠物档案、投喂、体重、照护记录、备注、选入的照片及设置保存在应用的本机存储中。开发者没有接收这些内容的服务器，没有云同步或远程查看功能。
- **备份与分享**：仅在你主动导出、分享或选择备份恢复时操作相关文件。导出的 ZIP、JSON 和 PDF 可能包含个人内容，未另行加密；你选择的文件位置或分享服务可能属于 iCloud 或其他第三方。卸载应用、丢失设备或清除存储可能导致本机数据丢失，请自行妥善保存备份。
- **权限**：照片选择器用于你指定的图片；通知权限在你主动申请或使用通知功能时请求，用于本地提醒和测试通知；启用应用锁时，身份验证由设备系统处理，应用不会获得指纹、面容模板或设备密码。应用锁不代表备份文件经过加密。
- **不使用的服务**：没有广告、分析统计、跟踪 SDK、开发者账号系统或应用内付费。
- **App Fair 模块**：App Fair 的设置模块会请求 `https://appfair.net/api/v1/apps.json`，读取应用目录并在本机缓存；请求包含模块版本的 User-Agent，服务器会收到 IP 地址等正常连接信息。此目录请求不包含日记或照片。打开 App Fair、GitHub、捐助或其他外部链接后，目标服务按其自己的隐私政策处理访问。App Fair 相关处理见其[隐私政策](https://appfair.org/privacy/)。不能因此把适配版描述为“完全不联网”。
- **系统服务**：Apple 的 App Store、系统备份或诊断设置由 Apple 与用户控制，开发者不会主动从应用上传记录；请同时查看相应系统设置和隐私政策。
- **管理与联系**：可在应用中修改或删除记录。当前实现删除记录或移除附件引用后，未引用的照片文件可能仍留在应用本机存储中；这不是立即彻底擦除文件的功能。卸载应用可清除其本机容器，系统备份、导出文件和分享副本需在各自位置另行管理或删除。问题请通过 [GitHub Issues](https://github.com/Zuozuo-Diary/Zuozuo-Diary/issues) 反馈。Issues 是公开的，请勿提交真实记录、照片、备份或凭据。

## English

- **Records and photos:** Pet profiles, feeding, weight, care events, notes, selected photos and settings are stored in the app's local device storage. The developer has no server receiving these records, cloud synchronization or remote-access feature.
- **Backup and sharing:** Files are exported, shared or restored on your request. ZIP, JSON and PDF exports may contain personal information and are not separately encrypted. Your chosen destination or sharing service may be iCloud or another third party. Uninstalling, losing the device or clearing storage can remove local data; keep your own backups.
- **Permissions:** The system photo picker accesses the images you select. Notification permission is requested when you choose to grant it or use notification features, for local reminders and test notifications. Optional app locking uses system device authentication; the app does not receive biometric templates or your device passcode. The app lock does not encrypt exported backups.
- **Excluded services:** No ads, analytics, tracking SDKs, developer-operated accounts or in-app purchases.
- **App Fair module:** The required settings module requests `https://appfair.net/api/v1/apps.json`, caches its app catalog locally and includes the module version in its User-Agent. The server receives ordinary connection metadata, including an IP address. Diary records and photos are not part of the catalog request. Opening App Fair, GitHub, donation or other external links invokes those services' own policies. See [App Fair privacy](https://appfair.org/privacy/). The adapted app must not be described as making no network connections.
- **System services:** Apple's App Store, system backups and diagnostic settings are controlled by Apple and the user. The developer does not initiate uploads of diary data; review the relevant system settings and policies.
- **Control and contact:** Edit or delete records inside the app. In the current implementation, removing a record or attachment reference may leave an unreferenced photo file in local app storage; this is not immediate secure erasure. Uninstalling clears the app's local container; manage or delete system backups and exported/shared copies separately. Contact the maintainer through [GitHub Issues](https://github.com/Zuozuo-Diary/Zuozuo-Diary/issues). Issues are public: do not attach real records, photos, backups or credentials.
