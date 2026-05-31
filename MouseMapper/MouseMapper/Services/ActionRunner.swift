//
//  ActionRunner.swift
//  MouseMapper
//
//  The Service that PERFORMS a MappingAction by calling macOS APIs. This is the
//  only place that triggers system gestures. See FRD §6.3.
//
//  All calls here are LOCAL OS calls (AppKit / CoreGraphics) — no network.
//

import AppKit
import CoreGraphics

/// Executes a `MappingAction` using the most robust available mechanism.
struct ActionRunner {

    /// Perform the given action.
    func run(_ action: MappingAction) {
        switch action {
        case .missionControl:
            // Launching the app is more reliable than a keycode (doesn't depend
            // on the keyboard's function-row setting). FRD §6.3.
            launchApp(named: "Mission Control")
        case .launchpad:
            launchApp(named: "Launchpad")
        case .appExpose:
            postKey(kVK_DownArrow, flags: .maskControl)   // Ctrl+Down (default)
        case .showDesktop:
            postKey(kVK_F11)                              // F11 (default Show Desktop)
        case .spaceLeft:
            postKey(kVK_LeftArrow, flags: .maskControl)   // Ctrl+Left
        case .spaceRight:
            postKey(kVK_RightArrow, flags: .maskControl)  // Ctrl+Right
        }
    }

    // MARK: - Mechanisms

    /// Launch a system app via `/usr/bin/open -a <name>`.
    private func launchApp(named name: String) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-a", name]
        try? task.run()
    }

    /// Synthesize a key press (down + up) with optional modifier flags.
    /// Used for gestures that have no app to launch (spaces, exposé, show desktop).
    private func postKey(_ keyCode: CGKeyCode, flags: CGEventFlags = []) {
        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        keyDown?.flags = flags
        keyUp?.flags = flags
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }
}

// MARK: - Virtual key codes (from Carbon's HIToolbox, stable values)

private let kVK_LeftArrow: CGKeyCode = 0x7B
private let kVK_RightArrow: CGKeyCode = 0x7C
private let kVK_DownArrow: CGKeyCode = 0x7D
private let kVK_F11: CGKeyCode = 0x67
