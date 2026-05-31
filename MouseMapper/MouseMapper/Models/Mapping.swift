//
//  Mapping.swift
//  MouseMapper
//
//  The THIRD model. It pairs an input with an action — one row in the settings
//  ("when THIS input happens, do THAT action"). See FRD §5.5.
//

import Foundation

/// A single remap rule: one `MouseInput` → one `MappingAction`.
///
/// This is a `struct`, not an enum, because it HAS several things at once
/// (an input AND an action AND an id) — it's a bundle of fields, not a choice.
struct Mapping: Codable, Identifiable, Hashable {

    /// A unique id for this mapping.
    ///
    /// `Identifiable` (which requires an `id`) is what lets SwiftUI render a
    /// list of mappings — same idea as Vue's `:key` in a `v-for`. `UUID()`
    /// generates a fresh unique value, and `= UUID()` gives it a default so we
    /// don't have to pass one in every time we create a Mapping.
    var id = UUID()

    /// The trigger — what the user pressed (e.g. `.button(4)`).
    var input: MouseInput

    /// The result — what should happen (e.g. `.missionControl`).
    var action: MappingAction
}
