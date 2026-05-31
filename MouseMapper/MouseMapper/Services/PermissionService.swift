//
//  PermissionService.swift
//  MouseMapper
//
//  The Service that checks and requests Accessibility permission — required to
//  create the event tap. See FRD §5.3.
//

import AppKit
import ApplicationServices

/// Wraps the macOS Accessibility (AX) trust APIs.
struct PermissionService {

    /// Is the app currently trusted for Accessibility? (No prompt.)
    func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    /// Ask the system to prompt the user for Accessibility access.
    /// Shows the system dialog if not already granted.
    func promptForAccess() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Open System Settings → Privacy & Security → Accessibility.
    func openAccessibilitySettings() {
        let urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}
