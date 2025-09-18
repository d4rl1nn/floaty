//
//  FloatyTestApp.swift
//  FloatyTest
//
//  Created by unnamddd_admin on 18.09.25.
//

import SwiftUI
import SwiftData

@main
struct FloatyTestApp: App {
    // Use an NSApplication delegate to show the panel on launch
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Keep a minimal scene so the app is valid; no normal windows are created
        Settings { EmptyView() }
    }
}
