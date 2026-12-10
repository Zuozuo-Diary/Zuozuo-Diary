// Copyright 2026 1AliceLiu; based on the Daybrite native Runner.
// SPDX-License-Identifier: GPL-2.0-or-later
import UIKit

@_silgen_name("day_main")
func day_main()
@_silgen_name("zuozuo_open_appfair")
func zuozuo_open_appfair()

// SwiftUI's settings row opens the real installed Day preferences provider on the UI thread.
let appFairObserver = NotificationCenter.default.addObserver(
    forName: Notification.Name("zuozuo.open.appfair"), object: nil, queue: .main
) { _ in zuozuo_open_appfair() }
day_main()
