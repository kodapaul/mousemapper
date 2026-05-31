//
//  AppConfig.swift
//  MouseMapper
//
//  The FOURTH and final model. This is the entire persisted state of the app —
//  what gets saved to and loaded from config.json. See FRD §5.6.
//

import Foundation

/// The app's complete saved settings.
///
/// A `struct` because it HAS several things at once: an on/off flag AND a list
/// of mappings. This single value IS the whole document that the `ConfigStore`
/// service will encode to `~/Library/Application Support/MouseMapper/config.json`.
struct AppConfig: Codable {

    /// The master on/off switch — the "layer." When false, the event tap is
    /// disabled and the mouse behaves natively (FRD FR-4). Defaults to on.
    var isEnabled: Bool = true

    /// All remap rules the user has configured. `[Mapping]` is an array of the
    /// struct we just built. Defaults to empty — a fresh install has no remaps,
    /// which is also the safe default (no left-click remaps, per SR-1).
    var mappings: [Mapping] = []

    // MARK: - Mutations
    //
    // These change AppConfig's own data, so they're `mutating` (required for
    // value-type structs). They only touch this struct's fields — no I/O, no
    // system calls — so they're fine to live on the model. Anything with side
    // effects (saving to disk, launching an action) stays in a Service.

    /// Flip the master on/off switch (the "layer").
    mutating func toggleEnabled() {
        isEnabled.toggle()
    }

    /// Remove every mapping (wipe all remap rules).
    mutating func clearMappings() {
        mappings.removeAll()
    }

    /// Remove one specific mapping by its id.
    ///
    /// `removeAll(where:)` deletes every element matching the test. `$0` is the
    /// shorthand name for "the current element" — so this reads: "remove the
    /// mapping whose id equals the one we were given."
    mutating func removeMapping(id: UUID) {
        mappings.removeAll { $0.id == id }
    }
}
