# App Store listing and review notes / 商店文案与审核说明

**Draft for the planned App Fair release. Not uploaded to App Store Connect.** These descriptions refer to the existing native iOS features and must be checked against the eventual Day build. The UI is currently Simplified Chinese; English listing text does not imply a translated English interface. See the [repository status](../README.md) and [CI runs](https://github.com/Zuozuo-Diary/Zuozuo-Diary/actions).

## 简体中文商店文案

- 名称：左左日记
- 副标题：简洁免费的宠物生活记录
- 关键词：宠物,猫咪,喂食,体重,记录,日记,照护,离线

记录小猫的每一餐，也记住一起生活的日常。

左左日记是一个简洁、免费的宠物照护记录工具，灵感来自作者的小猫左左。无需创建账号，日记与选入的照片保存在你的设备上。日常记录不依赖网络。

你可以为多只宠物建立档案，记录投喂、称重、驱虫、就医、用药与状态，在时间线中按关键词、类型和日期查找。食物管理与常用投喂预设让重复记录更方便。

查看指定月份与年份的体重变化，按周或月汇总饮食与照护。报告先预览，再保存 PDF；完整 ZIP 备份包含记录和照片，支持导入兼容的安卓备份。

还支持本地提醒与可选的设备身份验证。没有广告、订阅或付费功能。App Fair 的在线目录和外部链接需要网络，但不会通过目录请求上传日记或照片。

应用用于生活记录，不提供医疗诊断。请妥善保存备份；导出的备份文件未另行加密。当前界面为简体中文。

首次发行说明（待实际发行前复核）：左左日记首次通过 App Fair 发行，提供本地宠物记录、时间线、体重图表、报告及完整备份恢复。

## English listing

- Name: Zuozuo Diary
- Subtitle: A quiet, free pet-care diary
- Keywords: pet,cat,feeding,weight,diary,care,offline

Remember each meal and the everyday moments you share with your pets.

Inspired by the author's cat Zuozuo, this free pet diary keeps records and selected photos on your device. No account is required, and everyday record keeping works offline.

Create profiles for multiple pets. Record feeding, weight, deworming, vet visits, medication and observations, then find events by keyword, type or date in a chronological timeline. A food catalogue and feeding presets make repeated entries easier.

Explore weight charts for a selected month or year and weekly or monthly diet and care summaries. Preview a report before saving its PDF. Full ZIP backups include records and photos and can import compatible Android backups.

Local reminders and optional device authentication are included. There are no ads, subscriptions or paid features. The App Fair catalog and external links use the internet; catalog requests do not include your diary or photos.

This app records care information and does not provide medical diagnoses. Keep your own backups; exports are not separately encrypted. The current app interface is in Simplified Chinese.

First-release notes, to verify before release: Initial App Fair release with local pet records, timelines, weight charts, reports and full backup/restore.

## Reviewer walkthrough

No login, server account, payment or demo credentials are required. A new installation should be empty. Use fictional data only.

1. Open 宠物 (Pets), choose 添加宠物 (Add pet), enter a fictional name and save.
2. Use 今天 (Today) to add feeding and weight records. Check them in 记录 (Records), then exercise type, keyword and date filters.
3. Open 报告 (Reports), select the relevant month/year for weight charts and a period for the diet/care module. Preview a PDF and save/share it using the system sheet.
4. In 宠物, export a full ZIP backup. Import that ZIP, inspect the preview and explicitly confirm replacement. Only use disposable review data, because restore replaces the local diary.
5. If desired, enable a local reminder and allow notifications; enable device authentication only on a test device with an available device passcode/biometric setup. Denying optional permissions should not prevent ordinary record keeping.
6. In 宠物 (Pets), scroll to App Fair, open its actual settings group, then close settings and continue using the diary. This module is included in the Day build.

## Items still required before uploading

- Fully tested Day build. Requested catalog scope: iOS / Apple App Store only; the web target supplies the project website. Final inclusion remains subject to App Fair review.
- Actual package identifier, version/build and public source tag/commit.
- Generated project website and public privacy/support links for the submitted version.
- Real iPhone and iPad screenshots from that build, matching each declared storefront locale and supported device class.
- App privacy and age-rating answers verified against the final dependency set; the existing native app's answers cannot automatically cover a new networking module.
- A store-review contact provided through the appropriate private submission channel. GitHub's no-reply commit address is not a substitute for a monitored review contact.
- App Fair and Apple review; no installation link or availability date is promised here.
