// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
//! The Day host reuses the native diary and installs the real App Fair preferences provider.
use day::prelude::*;
use day_piece_settings::prelude::*;

mod capture;
mod pages;
day::resources!();
day::day_start!(options: res::window_options(), root);
pub mod swiftui {
    include!(concat!(env!("OUT_DIR"), "/day_swiftui.rs"));
}

pub fn root() -> impl Piece {
    let prefs = Preferences::new()
        .about(
            About::from_manifest()
                .website("https://zuozuo-diary.github.io/Zuozuo-Diary/")
                .source("https://github.com/Zuozuo-Diary/Zuozuo-Diary")
                .licenses(include_str!(
                    "../native-ui/Sources/ZuozuoViews/Resources/THIRD-PARTY-NOTICES.txt"
                ))
                .privacy("https://github.com/Zuozuo-Diary/Zuozuo-Diary/blob/main/docs/PRIVACY.md"),
        )
        .group(general_group(res::locales::ALL))
        .provider(&day_piece_appfair::APP_FAIR)
        .install();
    if day_piece_swiftui::support() == Support::Native {
        {
            let page = Signal::new(0_i64);
            capture::install(page);
            swiftui::ZuozuoDiaryView(page, capture::enabled())
        }
        .state_key("zuozuo.diary")
        .id(day::id!(diary_root))
        .any()
    } else {
        pages::project(prefs).any()
    }
}

/// Called from the iOS Runner's main-thread notification handler.
// SAFETY: this unique symbol and the native caller share the same no-argument C ABI.
#[unsafe(no_mangle)]
pub extern "C" fn zuozuo_open_appfair() {
    day_piece_settings::open_at("appfair");
}
