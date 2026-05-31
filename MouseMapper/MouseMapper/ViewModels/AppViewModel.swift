//
//  AppViewModel.swift
//  MouseMapper
//
//  The orchestrator. Holds observable state for the UI, owns the services, and
//  translates user intent into service calls + persistence. See FRD §9.
//
//  It never touches CGEvent/AppKit event types directly — that's the service's
//  job. It just coordinates: load config, apply it to the tap, save on change.
//

import AppKit
import Observation

@Observable
final class AppViewModel {

    // MARK: - Observable state (the UI reads these)

    /// The whole config (enabled flag + mappings). Source of UI truth.
    private(set) var config: AppConfig

    /// Whether Accessibility permission is currently granted.
    private(set) var hasPermission: Bool

    /// The most recently pressed mouse button number (nil until one is pressed).
    /// Used by the menu to offer "Add mapping for button N".
    private(set) var lastPressedButton: Int?

    /// UI hook: called (on the main thread) whenever a mouse button is pressed,
    /// so the view can update live during detect. Set by the view layer.
    var onButtonPressed: ((Int) -> Void)?

    // MARK: - Services (the outside world)

    private let store = ConfigStore()
    private let runner = ActionRunner()
    private let permissions = PermissionService()
    private let eventTap = EventTapService()

    // MARK: - Init

    init() {
        config = store.load()
        hasPermission = permissions.isTrusted()

        // Run the mapped action AFTER the tap callback returns (avoids re-entrancy).
        eventTap.onAction = { [weak self] action in
            DispatchQueue.main.async { self?.runner.run(action) }
        }
        // Always remember the last button pressed, for the "add mapping" menu,
        // and notify the view live (used during detect).
        eventTap.onButtonPressed = { [weak self] number in
            DispatchQueue.main.async {
                self?.lastPressedButton = number
                self?.onButtonPressed?(number)
            }
        }

        eventTap.start()
        applyState()
    }

    // MARK: - Permission

    func requestPermission() {
        permissions.promptForAccess()
        permissions.openAccessibilitySettings()
    }

    func refreshPermission() {
        hasPermission = permissions.isTrusted()
        if hasPermission { eventTap.start() }   // safe: no-op if already running
        applyState()
    }

    // MARK: - Enable / disable (the "layer")

    func setEnabled(_ on: Bool) {
        config.isEnabled = on
        persist()
    }

    // MARK: - Mappings

    /// Map a button to an action. Replaces any existing mapping for that button
    /// (so a button has at most one action — no duplicates).
    func addMapping(button: Int, action: MappingAction) {
        let input = MouseInput.button(button)
        config.mappings.removeAll { $0.input == input }
        config.mappings.append(Mapping(input: input, action: action))
        persist()
    }

    func removeMapping(_ mapping: Mapping) {
        config.removeMapping(id: mapping.id)
        persist()
    }

    func clearMappings() {
        config.clearMappings()
        persist()
    }

    // MARK: - Lifecycle

    func quit() {
        eventTap.stop()   // remove the layer before exiting
        NSApplication.shared.terminate(nil)
    }

    // MARK: - Private

    private func persist() {
        store.save(config)
        applyState()
    }

    private func applyState() {
        eventTap.isEnabled = config.isEnabled && hasPermission
        eventTap.mappings = config.mappings
    }
}
