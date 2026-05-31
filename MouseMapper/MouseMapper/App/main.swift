//
//  main.swift
//  MouseMapper
//
//  Entry point for the pure-AppKit app. A file named `main.swift` lets its
//  top-level code be the program entry — so we boot NSApplication ourselves
//  instead of using a SwiftUI `@main` App. No SwiftUI is loaded anywhere.
//

import AppKit

// Top-level entry. Wrapped in MainActor.assumeIsolated because main.swift runs on
// the main thread, and AppDelegate is main-actor-isolated (default isolation).
// `run()` blocks here until quit, so `delegate` stays retained for the app's life.
MainActor.assumeIsolated {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.run()
}
