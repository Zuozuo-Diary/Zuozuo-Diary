// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI

/// Provides a real UIWindowScene to integration tests without loading anyone's diary.
@main struct NativeTestHost: App {
    var body: some Scene { WindowGroup { Text("Native integration test host") } }
}
