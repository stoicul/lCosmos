import SwiftUI
import AppKit
import Combine

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public var statusItem: NSStatusItem?
    public var popover: NSPopover?
    public var mainWindow: NSWindow?
    public let appState = AppState()
    private var cancellables = Set<AnyCancellable>()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        // 1. Setup Status Bar Menu Item with strong template image and title
        setupStatusBarItem()

        // 2. Open and focus the Main Dashboard Window on launch
        showMainWindow()

        // 3. Observe active port count to update menu bar title dynamically
        appState.$activePortCount
            .receive(on: DispatchQueue.main)
            .sink { [weak self] count in
                self?.updateStatusBarTitle(count: count)
            }
            .store(in: &cancellables)
    }

    public func showMainWindow() {
        if mainWindow == nil {
            let dashboardView = DashboardView(appState: appState)
            let hostingController = NSHostingController(rootView: dashboardView)

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 980, height: 640),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "LocalCosmos — Local Port & Process Inspector"
            window.minSize = NSSize(width: 800, height: 500)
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
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            // Use universal template SF symbol 'network'
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            if let img = NSImage(systemSymbolName: "network", accessibilityDescription: "LocalCosmos")?.withSymbolConfiguration(config) {
                img.isTemplate = true
                button.image = img
            }
            button.imagePosition = .imageLeading
            button.title = " LocalCosmos"
            button.toolTip = "LocalCosmos: Click to inspect open ports & processes"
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

    private func updateStatusBarTitle(count: Int) {
        guard let button = statusItem?.button else { return }
        if count > 0 {
            button.title = " \(count)"
        } else {
            button.title = " LocalCosmos"
        }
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
