// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
//! Explicit, isolated store-image navigation; native hit testing is covered separately by XCTest.
use day::Case;
use day::prelude::Signal;
use std::cell::Cell;

thread_local! {
    static PAGE: Cell<Option<Signal<i64>>> = const { Cell::new(None) };
}

pub(crate) fn enabled() -> bool {
    std::env::var("ZUOZUO_CAPTURE_DEMO").as_deref() == Ok("1")
        && std::env::var("DAY_SCRIPT").is_ok_and(|s| !s.is_empty())
}

pub(crate) fn install(page: Signal<i64>) {
    PAGE.with(|slot| slot.set(Some(page)));
}

#[cfg(target_os = "ios")]
unsafe extern "C" {
    fn zuozuo_capture_status() -> i32;
}

fn status() -> i32 {
    #[cfg(target_os = "ios")]
    // SAFETY: the linked Swift package exports this no-argument C function. Day drives it on the UI thread.
    unsafe {
        zuozuo_capture_status()
    }
    #[cfg(not(target_os = "ios"))]
    {
        -1
    }
}

fn page_case(page: i64) -> Case {
    Case::headless()
        .requires_support("native SwiftUI", day_piece_swiftui::support)
        .run(move |drive| async move {
            if !enabled() {
                return Err(
                    "Capture requires ZUOZUO_CAPTURE_DEMO=1 and an explicit DAY_SCRIPT".into(),
                );
            }
            let signal = PAGE.with(Cell::get).ok_or("Native diary has not mounted")?;
            signal.set(page);
            for _ in 0..200 {
                if i64::from(status()) == page {
                    drive.wait_idle().await?;
                    drive.pause(0.3).await?;
                    return Ok(());
                }
                drive.pause(0.05).await?;
            }
            Err("Native page did not finish loading in the isolated capture session".into())
        })
}

#[day::test]
fn capture_today() -> Case {
    page_case(0)
}
#[day::test]
fn capture_records() -> Case {
    page_case(1)
}
#[day::test]
fn capture_reports() -> Case {
    page_case(2)
}
#[day::test]
fn capture_pets() -> Case {
    page_case(3)
}
