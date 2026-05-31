//
//  MouseInput.swift
//  MouseMapper
//
//  The FIRST model. It represents a mouse input we can intercept — modeled
//  after what macOS actually hands us in an event, NOT after a physical mouse.
//
//  Why this is first: every other type (actions, mappings, config) refers to a
//  MouseInput, so it's the foundation. See FRD §6.
//

import Foundation

/// A single mouse input the app can intercept.
///
/// This is an `enum`, not a `struct`, on purpose. We are not describing a mouse
/// (which would be a struct with fixed properties); we are tagging "one of a
/// fixed set of input events the OS gives us." A side button that may or may not
/// exist on a given mouse is just a `.button(n)` that may or may not ever fire —
/// no special handling needed.
enum MouseInput: Codable, Hashable {

    /// A physical button press, identified by the number macOS reports in the
    /// event field `kCGMouseEventButtonNumber`.
    ///
    /// Known numbers (see FRD §6.2):
    ///   0 = left, 1 = right, 2 = middle / wheel-click, 3+ = extra buttons.
    /// The M650 side button lives in the 3+ range — we confirm the exact number
    /// at runtime via Detect mode, because the OS never tells us up front.
    case button(Int)

    /// A scroll-wheel movement in a given direction. Scroll is a separate event
    /// type from buttons (it carries a delta, not a button number), so it gets
    /// its own case. Conservjustative / experimental in v1 (FRD §6.4).
    case scroll(ScrollDirection)

    // MARK: - Readability helpers
    //
    // Named shortcuts for the "magic numbers" macOS uses for the standard
    // buttons, so the rest of the code can say `.left` instead of `.button(0)`.
    // These are `static` (they belong to the type, accessed as `MouseInput.left`)
    // and are pure data — just nicknames for specific cases, no behavior.

    static let left = Self.button(0)
    static let right = Self.button(1)
    static let middle = Self.button(2)
}

/// The direction of a scroll-wheel movement.
///
/// `String`-backed so it serializes to readable JSON ("up" instead of an index),
/// and `CaseIterable` so the UI can list all options automatically — like
/// iterating an array of choices for a dropdown.
enum ScrollDirection: String, Codable, CaseIterable {
    case up
    case down
    case left
    case right
}
