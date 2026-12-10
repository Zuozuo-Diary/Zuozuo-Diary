// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
use crate::res;
use day::prelude::*;
use day_piece_settings::Prefs;

pub(crate) fn project(prefs: Prefs) -> impl Piece {
    scroll(
        column((
            label(res::str::app_title())
                .font(Font::LargeTitle)
                .a11y(|a| a.role(Role::Heading(1)))
                .id(day::id!(project_title)),
            label(res::str::project_intro()).id(day::id!(project_intro)),
            label(res::str::web_scope())
                .secondary()
                .id(day::id!(web_scope)),
            link(
                res::str::source_link(),
                "https://github.com/Zuozuo-Diary/Zuozuo-Diary",
            )
            .id(day::id!(source_link)),
            link(
                res::str::android_link(),
                "https://github.com/1AliceLiu/zuozuo-diary/releases",
            )
            .id(day::id!(android_link)),
            link(
                res::str::privacy_link(),
                "https://github.com/Zuozuo-Diary/Zuozuo-Diary/blob/main/docs/PRIVACY.md",
            )
            .id(day::id!(privacy_link)),
            button(res::str::appfair_settings())
                .action(move || {
                    prefs.open_at("appfair");
                })
                .id(day::id!(appfair_settings)),
        ))
        .spacing(Space::L)
        .padding(Space::XL)
        .max_width(680.0),
    )
}
