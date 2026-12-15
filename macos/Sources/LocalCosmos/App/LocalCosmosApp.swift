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

    /// Renders the Observatory 'l' orbital brand logo as a high-resolution macOS menu bar template image
    private func createMenuBarLogoImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

            let center = CGPoint(x: rect.midX, y: rect.midY)
            let w = rect.width
            let h = rect.height

            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setFillColor(NSColor.black.cgColor)

            // 1. Tilted orbital ring (-32 deg in Y-up matches +32 deg in Y-down)
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: -32 * .pi / 180)
            ctx.setLineWidth(1.1)
            ctx.strokeEllipse(in: CGRect(x: -w * 0.44, y: -h * 0.17, width: w * 0.88, height: h * 0.34))
            ctx.restoreGState()

            // 2. Filled central planet core
            let coreR = w * 0.27
            let coreRect = CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)
            ctx.fillEllipse(in: coreRect)

            // 3. Punch out Observatory 'l' glyph and orbital node cleanly
            let pt: (CGFloat, CGFloat) -> CGPoint = { x, y in
                let sx = 50.0 + (x - 50.0) * 1.2
                let sy = 50.0 + (y - 50.0) * 1.2
                return CGPoint(x: sx * 0.01 * w, y: (100.0 - sy) * 0.01 * h)
            }

            ctx.saveGState()
            ctx.setBlendMode(.destinationOut)

            let lPath = CGMutablePath()
            lPath.move(to: pt(49.0, 35.6))
            lPath.addLine(to: pt(49.0, 55.2))
            lPath.addCurve(to: pt(53.3, 59.1), control1: pt(49.0, 57.8), control2: pt(50.5, 59.1))
            lPath.addCurve(to: pt(56.5, 58.2), control1: pt(54.5, 59.1), control2: pt(55.6, 58.8))
            lPath.addLine(to: pt(57.5, 61.2))
            lPath.addCurve(to: pt(52.2, 62.5), control1: pt(56.0, 62.0), control2: pt(54.2, 62.5))
            lPath.addCurve(to: pt(45.0, 55.3), control1: pt(47.4, 62.5), control2: pt(45.0, 59.9))
            lPath.addLine(to: pt(45.0, 40.4))
            lPath.addLine(to: pt(41.8, 40.4))
            lPath.addCurve(to: pt(45.0, 37.4), control1: pt(42.0, 38.8), control2: pt(43.0, 37.7))
            lPath.closeSubpath()

            ctx.addPath(lPath)
            ctx.fillPath()

            let nodeCenter = pt(57.6, 43.8)
            let nodeR: CGFloat = 0.75
            ctx.fillEllipse(in: CGRect(x: nodeCenter.x - nodeR, y: nodeCenter.y - nodeR, width: nodeR * 2, height: nodeR * 2))
            ctx.restoreGState()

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
