//
//  EventTapService.swift
//  MouseMapper
//
//  The core Service: a CGEventTap that intercepts mouse-button events, turns the
//  raw event into a typed `MouseInput`, fires the mapped action, and swallows the
//  original (FR-12..15). Quitting/stopping removes the tap → mouse back to normal
//  (the "layer", NFR-5).
//
//  v1 intercepts `.otherMouseDown` only (side + middle buttons) — the safe core
//  use case. Left/right click and scroll are deferred (SR-1 / FRD §6.4).
//

import AppKit
import CoreGraphics

/// Manages the lifecycle of a CGEventTap and routes events into the app.
///
/// A `class` (not struct) because it owns long-lived shared state (the live tap)
/// and is referenced from a C callback via a pointer.
final class EventTapService {

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    // State the callback reads (set by the ViewModel). The session tap runs on
    // the main run loop, so these are touched on the main actor.
    var isEnabled = false
    var mappings: [Mapping] = []

    // Callbacks out to the ViewModel.
    var onAction: ((MappingAction) -> Void)?
    var onButtonPressed: ((Int) -> Void)?

    var isRunning: Bool { eventTap != nil }

    // MARK: - Lifecycle

    /// Create and enable the tap. Returns false if creation failed (almost always
    /// means Accessibility permission is missing — FR-6/8).
    @discardableResult
    func start() -> Bool {
        guard eventTap == nil else { return true }

        let mask: CGEventMask = (1 << CGEventType.otherMouseDown.rawValue)

        // The C callback cannot capture Swift context, so we pass `self` as an
        // opaque pointer (userInfo) and recover it here (FRD §9.2). The tap runs
        // on the main thread, so we assume main-actor isolation to call `handle`.
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let service = Unmanaged<EventTapService>.fromOpaque(userInfo).takeUnretainedValue()
            return MainActor.assumeIsolated {
                service.handle(type: type, event: event)
            }
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,                 // .defaultTap lets us modify/swallow
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return false
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    /// Tear down the tap → native mouse behavior returns.
    func stop() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    // MARK: - Event handling

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // NFR-6: the system can disable the tap (timeout / user input). Re-enable.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        guard type == .otherMouseDown else {
            return Unmanaged.passUnretained(event)
        }

        // Raw OS event → typed model.
        let buttonNumber = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        let input = MouseInput.button(buttonNumber)

        // Always remember the last button pressed, so the menu can offer to map
        // it (no separate "detect mode" needed). Just reporting a number — no
        // side effects, never swallows.
        onButtonPressed?(buttonNumber)

        guard isEnabled else { return Unmanaged.passUnretained(event) }

        // If this input is mapped, perform the action and swallow the original.
        if let mapping = mappings.first(where: { $0.input == input }) {
            onAction?(mapping.action)
            return nil   // FR-13: remap, not augment
        }

        return Unmanaged.passUnretained(event)
    }
}
