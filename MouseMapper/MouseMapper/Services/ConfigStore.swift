//
//  ConfigStore.swift
//  MouseMapper
//
//  The persistence Service. It loads and saves the app's `AppConfig` as JSON on
//  disk — the ONLY place that touches the config file. See FRD §5.6.
//
//  This is the "translator at the boundary": raw bytes on disk  ⇄  typed model.
//

import Foundation

/// Reads and writes the app configuration to
/// `~/Library/Application Support/MouseMapper/config.json`.
///
/// It's a `struct` because it holds no state — just two operations. (Stateful,
/// shared services like the event tap will be classes instead.)
struct ConfigStore {

    /// Where the config file lives. Computed each time from the user's
    /// Application Support directory so we never hardcode a path.
    private var fileURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "MouseMapper")
            .appending(path: "config.json")
    }

    // MARK: - Query (read)

    /// Load the saved config.
    ///
    /// Never throws: a missing file (first launch) or an unreadable/corrupt one
    /// falls back to safe defaults (FR-17). `try?` means "attempt this; if it
    /// throws, give me `nil` instead" — so the `guard` catches both "no file"
    /// and "bad file" and returns a fresh `AppConfig()`.
    func load() -> AppConfig {
        guard let data = try? Data(contentsOf: fileURL),
              let config = try? JSONDecoder().decode(AppConfig.self, from: data)
        else {
            return AppConfig()   // defaults: enabled, no mappings (also the safe state)
        }
        return config
    }

    // MARK: - Command (write)

    /// Save the config to disk as pretty-printed JSON.
    ///
    /// Pretty-printed + sorted keys keeps the file human-readable, which supports
    /// the auditability goal (NFR-7) — a user can open config.json and read it.
    /// Best-effort: if writing fails we log rather than crash; a later version
    /// could surface the error to the UI.
    func save(_ config: AppConfig) {
        do {
            // Ensure the MouseMapper folder exists before writing into it.
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )

            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(config)
            try data.write(to: fileURL)
        } catch {
            print("ConfigStore: failed to save config — \(error)")
        }
    }
}
