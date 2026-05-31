# MouseMapper — Progress & Reference

> Quick checkpoint of where the build is, the decisions made, and the Swift
> concepts covered. For the full spec see [FRD.md](FRD.md). Project guide:
> [../CLAUDE.md](../CLAUDE.md).

**Last updated:** 2026-05-31

---

## Where we are

- ✅ **MVP complete and building green.** Smoke-tested: launches as a menu-bar app
  (no dock icon), runs without crashing, quits cleanly. Code-signed with a real
  team (Accessibility grant will persist).
- ✅ All layers implemented: Models, Services, ViewModel, menu-bar View, app wiring.
- ✅ App Sandbox **disabled** (`ENABLE_APP_SANDBOX = NO`) — required for CGEventTap.
- ⏳ **Not yet runtime-verified by a human**: granting Accessibility + actually
  pressing the side button to confirm the remap fires. That step needs the user.

### Project layout (actual)
```
mousemapper/
├── README.md
├── docs/           FRD.md, PROGRESS.md
├── CLAUDE.md
└── MouseMapper/                 (Xcode project + git repo)
    └── MouseMapper/
        ├── App/        main.swift + AppDelegate.swift  (AppKit shell: NSStatusItem + NSPopover)
        ├── Models/     ✅ MouseInput, MappingAction, Mapping, AppConfig
        ├── Services/   ✅ EventTapService, ActionRunner, PermissionService, ConfigStore
        ├── ViewModels/ ✅ AppViewModel (@Observable)
        └── Views/      ✅ PopoverViewController (interactive AppKit UI)
```

**UI is pure AppKit (no SwiftUI).** Status-item button toggles an **NSPopover**
whose content is `PopoverViewController` (NSStackView + controls). Interactive
detect flow: click "Detect Button" → popover pins open + grays out → press your
mouse button → live updates → pick action from a dropdown → Add. Thanks to MVVM
this only touched the App/View layers — Models/Services/ViewModel were untouched.

### Footprint (measured, Release build)
- **Real memory ≈ 13 MB** (`phys_footprint` — what Activity Monitor shows).
- Idle CPU ≈ 0% (event-tap is callback-driven, not polling).
- Note: RSS reads ~68 MB but is misleading (counts shared OS framework pages);
  `phys_footprint` is the honest number.

### Known data
- **M650 side buttons report as 3 and 4.** (Detect mode confirmed — answers OQ-3.)

### Deferred (post-MVP)
- Launch at login (`SMAppService`) + install/uninstall scripts
- Scroll + left/right-click remapping (off for safety — SR-1 / §6.4)
- Custom keystroke actions

---

## The 4 models (done)

| Model | Kind | Role |
|---|---|---|
| `MouseInput` | enum (assoc. values) | the **trigger** — `.button(Int)` or `.scroll(ScrollDirection)` |
| `MappingAction` | enum (plain) | the **action** — Mission Control, Launchpad, etc. |
| `Mapping` | struct | one rule: input → action (+ `id`) |
| `AppConfig` | struct | the whole saved doc: `isEnabled` + `[Mapping]` (+ mutating helpers) |

Nesting: `AppConfig` → `[Mapping]` → each has a `MouseInput` + `MappingAction`.
This whole tree is what becomes `config.json`.

---

## Decisions log (with the why)

- **Storage = JSON file** at `~/Library/Application Support/MouseMapper/config.json`
  via `Codable`. **Not** SwiftData/SQLite — overkill for a tiny config, and a
  database would (a) break auditability (opaque file vs readable JSON) and
  (b) force rewriting value-type models into classes. Small config → JSON.
- **Architecture = MVVM + Service layer.** Dependency direction:
  **Model** (pure data, knows nothing) ← **Service** (touches OS/disk, the
  "outside world") ← **ViewModel** (orchestrates) ← **View** (UI). The model is
  passed around; it never calls out.
- **No network, ever (NFR-7).** No telemetry/accounts/sync. This is the whole
  reason to build it instead of using a third-party remapper.
- **Apple APIs are local.** Calling AppKit/CoreGraphics is in-process, not a
  network call — allowed and expected, lives inside Services.
- **Models hold only pure data + self-contained mutations** (e.g.
  `AppConfig.toggleEnabled()`). Anything with side effects (save, launch action)
  stays in Services.

---

## Key Swift concepts covered

- **enum vs struct** → "**is one of**" (enum) vs "**has a bunch of**" (struct).
- **Associated values** → `case button(Int)` carries data; still a fixed choice
  (like a TS discriminated union).
- **`static`** → belongs to the **type**, not an instance; one shared copy, not
  instantiated per object. Independent of `let`/`var`.
- **`let` vs `var`** → can't change / can change (Swift `let` ≈ JS `const`).
- **`Self` vs `self`** → capital `Self` = the type; lowercase `self` = the
  instance.
- **`mutating`** → required for a struct (value type) method that changes its own
  data.
- **value vs reference types** → struct/enum are copied (value); class is shared
  (reference).
- **Conformances** → `Codable` (JSON), `CaseIterable` (`.allCases`),
  `Identifiable` (`id` for SwiftUI lists), `Hashable`. Like TS `implements`, but
  Swift auto-synthesizes the implementation.

---

## Next steps

1. **Human runtime test**: run in Xcode, grant Accessibility, Detect your M650 side
   button, map it to Mission Control, confirm it fires. (Confirms the real button
   number — OQ-3.)
2. **Launch at login** via `SMAppService` + install/uninstall scripts.
3. Revisit scroll / left-right remapping (with SR-1 guard) if wanted.
4. Custom keystroke actions.

## Services built (reference)

- **`ConfigStore`** — load/save `config.json`. `load()` = query (defaults on
  failure), `save()` = command. `struct` (stateless).
- **`ActionRunner`** — performs a `MappingAction`: `open -a` for Mission
  Control/Launchpad; synthesized keystrokes for spaces/exposé/show-desktop.
- **`PermissionService`** — `AXIsProcessTrusted()` + prompt + open Settings.
- **`EventTapService`** — the `CGEventTap` (`class`, long-lived). C callback
  recovers `self` via an opaque pointer; uses `MainActor.assumeIsolated` (tap runs
  on the main run loop). Translates raw event → `MouseInput`, fires mapped action,
  returns `nil` to swallow the original. Re-enables on `tapDisabledBy*` (NFR-6).
