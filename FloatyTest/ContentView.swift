//  FloatyTestApp.swift
//  FloatyTest
//
//  App starts without a SwiftUI WindowGroup and shows the floating panel directly.

import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Optional: register global hotkey (⌘⌥Space)
        #if canImport(Carbon)
        HotKey().register()
        #endif

        // Show the floating panel immediately
        FloatingPanelController.shared.show { DefaultFlyoutView() }

        // Bring app to front so the panel is visible
        NSApp.activate(ignoringOtherApps: true)
    }
}
