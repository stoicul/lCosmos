import SwiftUI
import AppKit
import Combine
import UserNotifications

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    public var statusItem: NSStatusItem?
    public var popover: NSPopover?
    public var mainWindow: NSWindow?
    public let appState = AppState()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        // 1. Setup UNUserNotificationCenter delegate and authorization for desktop alerts
        setupNotificationCenter()

        // 2. Setup Status Bar Menu Item with matching Minimalist Orbital vector logo
        setupStatusBarItem()

        // 3. Open and focus the Main Dashboard Window on launch
        showMainWindow()
    }

    private func setupNotificationCenter() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Notification auth error: \(error.localizedDescription)")
            }
        }
    }

    // Displays native notification banner even when app is active/focused or in background
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge, .list])
    }

    // Handles clicking on the system notification outside the app
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let targetPID = userInfo["targetPID"] as? Int32

        Task { @MainActor in
            showMainWindow()
            if let pid = targetPID {
                appState.focusProcess(pid: pid)
            } else if let firstProc = appState.processes.first {
                appState.focusProcess(pid: firstProc.pid)
            }
        }
        completionHandler()
    }

    public func showMainWindow() {
        if mainWindow == nil {
            let dashboardView = DashboardView(appState: appState)
            let hostingController = NSHostingController(rootView: dashboardView)

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1020, height: 660),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "LocalCosmos — Local Port & Process Inspector"
            window.minSize = NSSize(width: 840, height: 520)
            window.isReleasedWhenClosed = false
            window.contentViewController = hostingController
            window.center()
            window.titlebarAppearsTransparent = true
            window.setFrameAutosaveName("LocalCosmosMainWindowAutosave")
            self.mainWindow = window
        }

        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupStatusBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = createMenuBarLogoImage()
            button.title = ""
            button.toolTip = "LocalCosmos: Quick Port & Process Inspector"
            button.action = #selector(togglePopover)
            button.target = self
        }
        self.statusItem = item

        let popover = NSPopover()
        popover.contentSize = NSSize(width: 395, height: 490)
        popover.behavior = .transient
        let popupView = MenuBarPopupView(appState: appState) { [weak self] in
            self?.popover?.performClose(nil)
            self?.showMainWindow()
        }
        popover.contentViewController = NSHostingController(rootView: popupView)
        self.popover = popover
    }

    /// Renders the exact Minimalist Orbital brand logo as a high-resolution macOS menu bar template image
    private func createMenuBarLogoImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

            let center = CGPoint(x: rect.midX, y: rect.midY)
            let w = rect.width
            let h = rect.height

            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setFillColor(NSColor.black.cgColor)

            // 1. Sweeping Orbit Ellipse (rotated -32 deg)
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: -32 * .pi / 180)
            ctx.setLineWidth(1.0)
            ctx.strokeEllipse(in: CGRect(x: -w * 0.47, y: -h * 0.21, width: w * 0.94, height: h * 0.42))
            ctx.restoreGState()

            // 2. Central Cosmos Circle
            ctx.setLineWidth(1.35)
            let circleRect = CGRect(x: center.x - w * 0.32, y: center.y - h * 0.32, width: w * 0.64, height: h * 0.64)
            ctx.strokeEllipse(in: circleRect)

            // 3. Port Socket Cut-out Notch at bottom right (rotated 45 deg)
            ctx.saveGState()
            ctx.translateBy(x: center.x + w * 0.19, y: center.y - h * 0.19)
            ctx.rotate(by: 45 * .pi / 180)
            ctx.setLineWidth(1.1)
            ctx.stroke(CGRect(x: -1.5, y: -2, width: 3, height: 4))
            ctx.restoreGState()

            // 4. Center 3 Network State Indicator Dots
            let dotR: CGFloat = 1.05
            let spacing: CGFloat = 2.4
            ctx.fillEllipse(in: CGRect(x: center.x - spacing - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2))
            ctx.fillEllipse(in: CGRect(x: center.x - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2))
            ctx.fillEllipse(in: CGRect(x: center.x + spacing - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2))

            return true
        }
        image.isTemplate = true
        return image
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button, let popover = popover else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }
}
