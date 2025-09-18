//  FloatingPanel.swift
//  FloatyTest
//
//  Created by unnamddd_admin on 18.09.25.
//

import AppKit
import SwiftUI

#if canImport(Carbon)
    import Carbon
#endif

// MARK: - Floating panel (borderless, above menu bar, SwiftUI content)

// Panel that accepts key status even when borderless
final class AcceptsKeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class FloatingPanelController: NSWindowController {
    static let shared = FloatingPanelController()

    private var host: NSHostingView<AnyView>?

    private var expandedSize: NSSize = .init(width: 640, height: 420)
    private var collapsedHeight: CGFloat = 48
    private var isExpanded = false
    private let animDuration: TimeInterval = 0.22

    private var collapseWorkItem: DispatchWorkItem?

    private func hoverChanged(_ inside: Bool) {
        if inside {
            collapseWorkItem?.cancel()
            setExpanded(true)
        } else {
            let work = DispatchWorkItem { [weak self] in self?.setExpanded(false) }
            collapseWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
        }
    }

    private func animateResize(height: CGFloat) {
        guard let panel = self.window else { return }
        let current = panel.frame
        let top = current.maxY  // pin to top edge
        var target = current
        target.size.height = height
        target.origin.y = top - height
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = animDuration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(target, display: true)
        }
    }

    func setExpanded(_ expand: Bool) {
        guard expand != isExpanded else { return }
        isExpanded = expand
        let target = expand ? expandedSize.height : collapsedHeight
        animateResize(height: target)
    }

    /// Show a floating, borderless panel positioned at the very top of the screen (ignoring the menu bar).
    func show<Content: View>(
        @ViewBuilder _ content: @escaping () -> Content,
        width: CGFloat = 640,
        height: CGFloat = 420,
        collapsed collapsedHeightOverride: CGFloat? = nil,
        on screen: NSScreen? = NSScreen.main
    ) {
        guard let scr = screen ?? NSScreen.main else { return }

        self.expandedSize = .init(width: width, height: height)
        self.collapsedHeight = collapsedHeightOverride ?? (NSStatusBar.system.thickness + 10)
        self.isExpanded = false
        let initialHeight = self.collapsedHeight

        // Create a borderless panel that can become key for keyboard input
        let panel = AcceptsKeyPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: initialHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )

        panel.isFloatingPanel = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = false
        panel.isMovableByWindowBackground = true
        panel.level = .init(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)) + 10)  // sits above menu bar; use .popUpMenu for even higher
        panel.isMovableByWindowBackground = false
        panel.isMovable = false

        panel.orderFrontRegardless()

        // Position at very top-center of full screen frame (ignores menu bar safe area)
        let f = scr.frame
        let x = f.midX - width / 2
        let y = f.maxY - initialHeight
        panel.setFrame(NSRect(x: x, y: y, width: width, height: initialHeight), display: true)

        // Host SwiftUI content (no content while collapsed)
        let contentView = AnyView(
            HoverExpander(
                collapsedHeight: initialHeight,
                onHoverChange: { inside in
                    FloatingPanelController.shared.hoverChanged(inside)
                }
            ) {
                content()  // only created when hovering
            }
            .frame(
                minWidth: width, maxWidth: width, minHeight: initialHeight, maxHeight: .infinity,
                alignment: .top
            )
            .background(Color.black)
            .clipShape(BottomCornersRoundedRectangle(radius: 12))
        )
        let host = NSHostingView(rootView: contentView)
        panel.contentView = host
        // Ensure absolutely no system border/halo and crisp rounded corners
        panel.hasShadow = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        host.wantsLayer = true
        if let layer = host.layer {
            layer.masksToBounds = true
            layer.cornerRadius = 0
            if #available(macOS 12.0, *) {
                layer.cornerCurve = .continuous
            }
        }

        self.window = panel
        self.host = host
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    /// Toggle visibility; builds content on demand
    func toggle<Content: View>(@ViewBuilder _ builder: @escaping () -> Content) {
        if let w = window, w.isVisible {
            w.orderOut(nil)
        } else {
            show { builder() }
        }
    }

    /// Close programmatically
    func closePanel() {
        window?.orderOut(nil)
    }
}

// MARK: - Global HotKey (⌘⌥Space by default)
#if canImport(Carbon)
    // Note: If you also use CGEvent taps elsewhere, macOS may log
    // "Unable to obtain a task name port right..." without breaking hotkeys.
    final class HotKey {
        private var ref: EventHotKeyRef?
        private var handlerInstalled = false

        func register(
            keyCode: UInt32 = UInt32(kVK_Space), mods: UInt32 = UInt32(cmdKey | optionKey)
        ) {
            let hotKeyID = EventHotKeyID(signature: OSType("FLYT".fourCC), id: 1)
            RegisterEventHotKey(keyCode, mods, hotKeyID, GetEventDispatcherTarget(), 0, &ref)

            guard !handlerInstalled else { return }
            handlerInstalled = true

            var eventSpec = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(
                GetEventDispatcherTarget(),
                { (_, eventRef, _) -> OSStatus in
                    var hk = EventHotKeyID()
                    GetEventParameter(
                        eventRef, EventParamName(kEventParamDirectObject),
                        EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size,
                        nil, &hk)
                    if hk.signature == OSType("FLYT".fourCC) {
                        FloatingPanelController.shared.toggle { DefaultFlyoutView() }
                    }
                    return noErr
                }, 1, &eventSpec, nil, nil)
        }

        deinit {
            if let r = ref { UnregisterEventHotKey(r) }
        }
    }
#endif

// MARK: - Helper
extension String {
    fileprivate var fourCC: OSType {
        var result: OSType = 0
        for c in utf8.prefix(4) { result = (result << 8) + OSType(c) }
        return result
    }
}

// MARK: - HoverExpander view
struct HoverExpander<Content: View>: View {
    var collapsedHeight: CGFloat
    var onHoverChange: (Bool) -> Void
    @ViewBuilder var content: () -> Content
    @State private var hovering = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Collapsed placeholder or full content
            Group {
                if hovering {
                    content()
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else {
                    Rectangle()
                        .fill(Color.black)
                        .frame(height: collapsedHeight)
                        .transition(.opacity)
                }
            }

            // Persistent, full-size hover detector (covers current bounds during animation)
            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .onHover { inside in
                    hovering = inside
                    onHoverChange(inside)
                }
        }
        .animation(.easeInOut(duration: 0.18), value: hovering)
    }
}

// MARK: - BottomCornersRoundedRectangle Shape
struct BottomCornersRoundedRectangle: Shape {
    var radius: CGFloat = 12

    func path(in rect: CGRect) -> Path {
        let width = rect.size.width
        let height = rect.size.height
        let tr: CGFloat = 0  // top right radius
        let tl: CGFloat = 0  // top left radius
        let bl: CGFloat = radius  // bottom left radius
        let br: CGFloat = radius  // bottom right radius

        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: width, y: 0))
        path.addLine(to: CGPoint(x: width, y: height - br))
        path.addArc(
            center: CGPoint(x: width - br, y: height - br), radius: br,
            startAngle: Angle(degrees: 0), endAngle: Angle(degrees: 90), clockwise: false)
        path.addLine(to: CGPoint(x: bl, y: height))
        path.addArc(
            center: CGPoint(x: bl, y: height - bl), radius: bl,
            startAngle: Angle(degrees: 90), endAngle: Angle(degrees: 180), clockwise: false)
        path.addLine(to: CGPoint(x: 0, y: 0))
        return path
    }
}

// MARK: - Minimal default SwiftUI view for quick testing
struct DefaultFlyoutView: View {
    @State private var query = ""
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                TextField("Type…", text: $query)
                    .textFieldStyle(.roundedBorder)
            }
            .padding(12)
            Divider()
            ScrollView {
                Text("Hello from the floating panel!")
                    .padding()
            }
        }
        .padding(6)
    }
}
