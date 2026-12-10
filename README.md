# 左左日记 / Zuozuo Diary

| 今天 · Today | 记录 · Timeline | 报告 · Reports | 宠物 · Pets |
| --- | --- | --- | --- |
| <img src="docs/screenshots/today.png" width="200" alt="投喂和今天的照护记录"> | <img src="docs/screenshots/records.png" width="200" alt="可筛选的记录时间线"> | <img src="docs/screenshots/reports.png" width="200" alt="月度和年度体重图"> | <img src="docs/screenshots/pets.png" width="200" alt="宠物档案与本地备份"> |

实际 iPhone 模拟器截图，使用演示数据。/ Actual iPhone simulator captures with synthetic data.

[简体中文](#简体中文) · [English](#english)

## 简体中文

灵感来自作者的小猫左左的免费离线宠物照护日记。这是用于 App Fair 发布的标准 Day 项目，复用原生 iOS 功能；当前仍在构建测试与上架准备阶段，尚无 App Store 下载链接。

作者不喜欢用日历记录事件，希望用一个简洁、不收费的工具记下小猫的日常，于是有了左左日记。

| 功能 | 内容 |
| --- | --- |
| 多宠物 | 档案、食物与投喂预设 |
| 时间线 | 饮食、体重、驱虫、就医、用药、状态，支持照片与筛选 |
| 报告 | 月／年体重图、周／月饮食照护汇总、PDF 预览保存 |
| 本地数据 | 完整 ZIP 备份恢复、兼容安卓备份、设备身份验证 |

日记和照片保存在本机，无广告、订阅或付费功能。App Fair 设置模块的在线目录与外部链接会联网，详见[隐私说明](docs/PRIVACY.md)。当前原生日记界面为简体中文，网页目标为项目介绍页。

[原安卓项目与下载](https://github.com/1AliceLiu/zuozuo-diary) · [上架讨论](https://github.com/orgs/appfair/discussions/11) · [问题反馈](https://github.com/Zuozuo-Diary/Zuozuo-Diary/issues)

## English

A quiet, free pet-care diary inspired by Zuozuo the cat. This standard Day project reuses the native iOS diary and is being prepared for App Fair. No App Store release is available yet.

The author wanted a simple, free way to record everyday care without organizing events in a calendar.

Features include multiple pets, feeding and care records, photos, searchable timelines, monthly/yearly weight charts, period reports, PDF previews, full ZIP backup/restore, local reminders and optional device authentication. The diary UI is currently Simplified Chinese. The web target provides project information rather than diary storage.

The diary stays local. The App Fair catalog and external links use the internet; see the [privacy disclosure](docs/PRIVACY.md). Existing Android releases remain in the [original repository](https://github.com/1AliceLiu/zuozuo-diary).

## Development

See [migration notes](docs/MIGRATION.md). `native-core` contains the preserved data/backup contract, `native-ui` the SwiftUI package, and `src` the Day host and App Fair settings. The iOS minimum is 17.0.

```sh
cargo fmt --all -- --check
cargo test --locked
cargo clippy --all-targets --locked -- -D warnings
day lint --strict
swift test --package-path native-core
day launch -t ios-uikit --script dayscript/ios.yaml --env ZUOZUO_CAPTURE_DEMO=1
```

The iOS screenshot command uses synthetic data in isolated simulator storage. Normal launches start with the user's own local diary. CI additionally runs `native-tests` against the real Day bundle; see [validation instructions](docs/VALIDATION.md).

GPL-2.0-or-later; see [LICENSE.md](LICENSE.md) and the complete [LICENSE.txt](LICENSE.txt). Authors retain copyright. GPL-compliant redistribution, including sales, is permitted. Official releases remain free. Third-party components retain their own licenses.
