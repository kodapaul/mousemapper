//
//  MappingAction.swift
//  MouseMapper
//
//  The SECOND model. It represents WHAT should happen when a mapped input fires
//  — the macOS action to perform. See FRD §3.1 (in-scope actions) and §6.3.
//

import Foundation

/// A macOS action that a `MouseInput` can be mapped to.
///
/// This is the "easy" kind of enum — a plain, fixed list of choices with NO
/// associated values (unlike `MouseInput`, where `.button` carried a number).
/// Each case is self-contained: ".launchpad" tells you everything.
///
/// `String`-backed so it saves to readable JSON, and `CaseIterable` so the UI
/// can list every action automatically in a picker (loop over `.allCases`).
///
/// Note: this enum only NAMES the actions. The code that actually *performs*
/// them (launches Mission Control, etc.) lives in a Service (`ActionRunner`),
/// never here — models stay pure data.
enum MappingAction: String, Codable, CaseIterable {
    case missionControl
    case appExpose
    case launchpad
    case showDesktop
    case spaceLeft
    case spaceRight
}
