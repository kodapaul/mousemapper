//
//  AppDelegate.swift
//  MouseMapper
//
//  Pure AppKit shell: a menu-bar status item whose button toggles an NSPopover
//  containing the interactive UI (PopoverViewController). No SwiftUI → low memory.
//
//  Models / Services / AppViewModel are unchanged — only the View layer differs.
//

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {

    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var viewModel: AppViewModel!

    /// Watches for clicks outside the popover so we can close it (transient
    /// dismissal is unreliable for status-bar popovers).
    private var outsideClickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu-bar-only app: no dock icon, not in the app switcher.
        NSApp.setActivationPolicy(.accessory)

        viewModel = AppViewModel()

        // The popover holds the interactive UI.
        let controller = PopoverViewController(viewModel: viewModel)
        popover = NSPopover()
        popover.contentViewController = controller
        popover.behavior = .transient          // closes when you click away (except during detect)
        popover.delegate = self
        controller.popover = popover

        // The menu-bar icon; clicking its button toggles the popover.
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(
            systemSymbolName: "computermouse.fill",
            accessibilityDescription: "MouseMapper"
        )
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusItemClicked)
        // Fire our action for BOTH left and right clicks so we can tell them apart.
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    // MARK: - Status item click routing

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp
            || (event?.modifierFlags.contains(.control) ?? false)
        if isRightClick {
            showQuickMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        if popover.isShown { popover.performClose(nil) } else { showPopover() }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate()
        startOutsideClickMonitor()
    }

    // MARK: - Right-click quick menu

    private func showQuickMenu() {
        if popover.isShown { popover.performClose(nil) }
        // Temporarily assign a menu and click — AppKit positions it correctly under
        // the status item. performClick blocks until it closes, so we then clear it
        // (otherwise left-click would show the menu instead of the popover).
        statusItem.menu = buildQuickMenu()
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func buildQuickMenu() -> NSMenu {
        let menu = NSMenu()

        let open = NSMenuItem(title: "Open MouseMapper…", action: #selector(openFromMenu), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        let enabled = NSMenuItem(title: "Enabled", action: #selector(toggleEnabledQuick), keyEquivalent: "")
        enabled.target = self
        enabled.state = viewModel.config.isEnabled ? .on : .off
        menu.addItem(enabled)

        menu.addItem(.separator())

        // Glance at current mappings (display only)
        if viewModel.config.mappings.isEmpty {
            let none = NSMenuItem(title: "No mappings", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        } else {
            for mapping in viewModel.config.mappings {
                let item = NSMenuItem(title: quickLabel(mapping), action: nil, keyEquivalent: "")
                item.isEnabled = false
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit MouseMapper", action: #selector(quitFromMenu), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    private func quickLabel(_ mapping: Mapping) -> String {
        let input: String
        switch mapping.input {
        case .button(let n): input = "Button \(n)"
        case .scroll(let d): input = "Scroll \(d.rawValue)"
        }
        return "\(input)  →  \(mapping.action.displayName)"
    }

    @objc private func openFromMenu() {
        if !popover.isShown { showPopover() }
    }

    @objc private func toggleEnabledQuick() {
        viewModel.setEnabled(!viewModel.config.isEnabled)
    }

    @objc private func quitFromMenu() {
        viewModel.quit()
    }

    // MARK: - Close on outside click

    private func startOutsideClickMonitor() {
        guard outsideClickMonitor == nil else { return }
        // Global monitor fires only for clicks in OTHER apps / the desktop —
        // i.e. outside our popover. Clicks inside the popover are local events
        // and don't trigger this, so the popover stays open while you use it.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            guard let self, self.popover.isShown else { return }
            // Don't close while pinned for detect (.applicationDefined).
            if self.popover.behavior != .applicationDefined {
                self.popover.performClose(nil)
            }
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }
}
