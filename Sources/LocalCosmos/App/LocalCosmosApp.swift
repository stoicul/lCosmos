import SwiftUI
import AppKit
import Combine

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public var statusItem: NSStatusItem?
    public var popover: NSPopover?
    public var mainWindow: NSWindow?
    public let appState = AppState()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        // 1. Setup Status Bar Menu Item (clean icon only, no numbers)
        setupStatusBarItem()

        // 2. Open and focus the Main Dashboard Window on launch
        showMainWindow()
    }

    public func showMainWindow() {
        if mainWindow == nil {
            let dashboardView = DashboardView(appState: appState)
            let hostingController = NSHostingController(rootView: dashboardView)

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1000, height: 650),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "LocalCosmos — Local Port & Process Inspector"
            window.minSize = NSSize(width: 820, height: 520)
            window.isReleasedWhenClosed = false
            window.contentViewController = hostingController
            window.center()
            window.setFrameAutosaveName("LocalCosmosMainWindowAutosave")
            self.mainWindow = window
        }

        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupStatusBarItem() {
        // Clean menu bar icon without number badge
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            if let img = NSImage(systemSymbolName: "network", accessibilityDescription: "LocalCosmos")?.withSymbolConfiguration(config) {
                img.isTemplate = true
                button.image = img
            }
            button.title = ""
            button.toolTip = "LocalCosmos: Quick Port & Process Inspector"
            button.action = #selector(togglePopover)
            button.target = self
        }
        self.statusItem = item

        let popover = NSPopover()
        popover.contentSize = NSSize(width: 390, height: 480)
        popover.behavior = .transient
        let popupView = MenuBarPopupView(appState: appState) { [weak self] in
            self?.popover?.performClose(nil)
            self?.showMainWindow()
        }
        popover.contentViewController = NSHostingController(rootView: popupView)
        self.popover = popover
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
