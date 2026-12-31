import SwiftUI
import AppKit
import Combine
import UserNotifications

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    public var statusItem: NSStatusItem?
    public var popover: NSPopover?
    public var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    public let appState = AppState()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = makeMainMenu()

        // 1. Setup UNUserNotificationCenter delegate and authorization for desktop alerts
        setupNotificationCenter()

        // 2. Setup Status Bar Menu Item with matching Minimalist Orbital vector logo
        setupStatusBarItem()

        // 3. Open and focus the Main Dashboard Window on launch
        showMainWindow()
    }

    private func setupNotificationCenter() {
        guard AppState.canNotify else { return }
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
        let target = userInfo["target"] as? String ?? AppState.local

        Task { @MainActor in
            showMainWindow()
            if let pid = targetPID { appState.focusProcess(pid: pid, on: target) }
        }
        completionHandler()
    }

    public func showMainWindow() {
        if mainWindow == nil {
            let dashboardView = DashboardView(appState: appState)
            let hostingController = NSHostingController(rootView: dashboardView)

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1180, height: 740),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "pCosmos"
            window.minSize = NSSize(width: 840, height: 520)
            window.isReleasedWhenClosed = false
            window.contentViewController = hostingController
            window.center()
            window.titlebarAppearsTransparent = true
            window.setFrameAutosaveName("pCosmosMainWindowAutosave")
            self.mainWindow = window
        }

        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Without a menu, standard shortcuts such as copy, paste and quit do nothing, also in text fields.
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        func add(_ title: String, _ items: [NSMenuItem]) {
            let menu = NSMenu(title: title)
            menu.items = items
            let item = NSMenuItem()
            item.submenu = menu
            main.addItem(item)
        }
        func item(_ title: String, _ action: Selector, _ key: String, target: AnyObject? = nil) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = target
            return item
        }
        add("pCosmos", [
            item("About pCosmos", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""),
            .separator(),
            item("Settings…", #selector(showSettings), ",", target: self),
            .separator(),
            item("Hide pCosmos", #selector(NSApplication.hide(_:)), "h"),
            item("Quit pCosmos", #selector(NSApplication.terminate(_:)), "q"),
        ])
        add("Edit", [
            item("Undo", Selector(("undo:")), "z"),
            item("Redo", Selector(("redo:")), "Z"),
            .separator(),
            item("Cut", #selector(NSText.cut(_:)), "x"),
            item("Copy", #selector(NSText.copy(_:)), "c"),
            item("Paste", #selector(NSText.paste(_:)), "v"),
            item("Select All", #selector(NSText.selectAll(_:)), "a"),
        ])
        add("Window", [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Close", #selector(NSWindow.performClose(_:)), "w"),
            item("Open pCosmos", #selector(openMainWindow), "0", target: self),
        ])
        return main
    }

    @objc private func openMainWindow() { showMainWindow() }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(appState: appState)))
            window.title = "pCosmos Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func setupStatusBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = createMenuBarLogoImage()
            button.title = ""
            button.toolTip = "pCosmos: Process & Port Inspector"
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

    /// Renders the Observatory 'p' orbital brand logo as a high-resolution macOS menu bar template image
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

            // 3. Punch out Observatory 'p' glyph and orbital node cleanly
            let pt: (CGFloat, CGFloat) -> CGPoint = { x, y in
                let sx = 50.0 + (x - 50.0) * 1.2
                let sy = 50.0 + (y - 50.0) * 1.2
                return CGPoint(x: sx * 0.01 * w, y: (100.0 - sy) * 0.01 * h)
            }

            ctx.saveGState()
            ctx.setBlendMode(.destinationOut)

            let stem = CGMutablePath()
            stem.move(to: pt(46.6, 36.2))
            stem.addLine(to: pt(46.6, 64.0))
            stem.addLine(to: pt(42.6, 64.0))
            stem.addLine(to: pt(42.6, 41.0))
            stem.addLine(to: pt(39.4, 41.0))
            stem.addCurve(to: pt(42.6, 38.0), control1: pt(39.6, 39.4), control2: pt(40.6, 38.3))
            stem.closeSubpath()

            ctx.addPath(stem)
            ctx.fillPath()

            let nodeCenter = pt(52.4, 46.6)
            let bowlR = 7.8 * 1.2 * 0.01 * w
            ctx.setLineWidth(4.0 * 1.2 * 0.01 * w)
            ctx.strokeEllipse(in: CGRect(x: nodeCenter.x - bowlR, y: nodeCenter.y - bowlR, width: bowlR * 2, height: bowlR * 2))

            let nodeR: CGFloat = 0.5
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

    public func applicationWillTerminate(_ notification: Notification) {
        appState.closeAll()
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }
}
