# MouseMapper — Functional Requirements Document (FRD)

**Status:** Draft v1
**Last updated:** 2026-05-31
**Owner:** paulfdelavega@gmail.com
**Target platform:** macOS 26.x (Tahoe), Apple Silicon (arm64)

---

## 1. Purpose & Vision

MouseMapper is a native macOS **menu-bar application** that remaps the inputs of a
connected mouse (primary target: **Logitech Signature M650**) to custom macOS
actions — for example, mapping a side button to **Mission Control**.

It behaves as a **live remapping layer**:

- **While the app is running** → mouse inputs are intercepted and remapped.
- **When the app is quit** → the layer is removed and the mouse behaves 100%
  normally again. Nothing on the system is permanently modified.

No third-party software is used (no Logi Options+, BetterTouchTool, or Karabiner).
The app is fully self-compiled Swift with **zero third-party dependencies**.

### 1.1 Core mental model

The macOS `CGEventTap` *is* the layer. It exists only while the process is alive.
Killing the process removes the tap, and macOS routes mouse events normally.
This is the foundation of the "quit = back to normal" guarantee.

---

## 2. Background & Constraints

- macOS provides **no built-in** (terminal or GUI) way to remap mouse buttons.
  A `CGEventTap` running inside a persistent process is the only no-app route.
- The app **must** be granted **Accessibility** permission
  (System Settings → Privacy & Security → Accessibility) to create the event tap.
  This is an unavoidable one-time prompt.
- Accessibility (TCC) permission is tied to the binary's **path + code signature**.
  Rebuilding or moving an unsigned binary can revoke the grant. To make the
  permission stick across rebuilds, the build step **ad-hoc codesigns** the app
  (`codesign -s -`).
- The M650 has a finite set of physical inputs: left click, right click,
  middle/wheel click, and side button(s). The app cannot invent inputs that do
  not physically exist on the device.
- The exact button **number** of the M650 side button is unknown and varies by
  device/firmware (likely 3 or 4). The app must include a **Detect mode** to
  identify it live.

---

## 3. Scope

### 3.1 In scope (v1)

- Menu-bar app (no dock icon) with enable/disable, mapping UI, detect mode, quit.
- Intercept and remap these inputs:
  - Side button(s) — `otherMouseDown`
  - Middle / wheel click — `otherMouseDown` (button 2)
  - Scroll wheel — `scrollWheel` (conservative / experimental, see §6.4)
  - Left / right click — `leftMouseDown` / `rightMouseDown` (guarded, see §8)
- Mappable actions (system gestures):
  - Mission Control
  - App Exposé
  - Launchpad
  - Show Desktop
  - Move Space Left
  - Move Space Right
- Detect mode to identify pressed button numbers live.
- Persist mappings across launches (config file).
- Launch at login (LaunchAgent).
- Swallow the original input when a mapping fires (remap, not augment).

### 3.2 Out of scope (v1 — candidates for later)

- Custom arbitrary keystroke mapping (e.g. map a button to ⌘-Tab).
- Per-application mappings (different maps per active app).
- Full scroll-gesture synthesis (scroll → pinch-zoom / swipe).
- Profiles / multiple devices / device-specific filtering by vendor ID.
- Recording macros or chord/sequence triggers.
- App notarization / distribution outside the local machine.

---

## 4. Personas & Primary Use Case

**Primary user:** A developer on macOS who wants their M650 side button to open
Mission Control without installing Logi Options+.

**Primary flow:**
1. Launch MouseMapper → it appears in the menu bar.
2. (First run) Grant Accessibility permission via guided prompt.
3. Open the menu → "Detect a button" → press the side button → app shows
   "Button 4 detected."
4. Map Button 4 → Mission Control.
5. Press the side button → Mission Control opens.
6. Quit the app → side button reverts to its native behavior.

---

## 5. Functional Requirements

IDs are referenced by CLAUDE.md and future tasks/commits.

### 5.1 Menu-bar presence
- **FR-1** The app SHALL run as a menu-bar app (`LSUIElement` / `NSStatusItem`)
  with no dock icon.
- **FR-2** The menu SHALL show: an **Enabled** toggle, a list of input mappings,
  a **Detect** action, a **Launch at Login** toggle, and **Quit**.
- **FR-3** The menu-bar icon SHALL visually reflect enabled vs disabled state.

### 5.2 Enable / disable (the "layer")
- **FR-4** Toggling **Enabled off** SHALL disable the event tap so all mouse
  inputs behave natively, without quitting the app.
- **FR-5** **Quit** SHALL fully tear down the event tap and exit, restoring native
  mouse behavior.

### 5.3 Permissions
- **FR-6** On launch, the app SHALL detect whether it has Accessibility permission.
- **FR-7** If permission is missing, the app SHALL present a clear explanation and
  a button that opens the Accessibility settings pane
  (`x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility`).
- **FR-8** The app SHALL recover gracefully (re-create the tap) once permission is
  granted, without requiring a manual restart where feasible.

### 5.4 Detect mode
- **FR-9** Detect mode SHALL listen for mouse-down events and report the
  **button number** of the pressed button to the user.
- **FR-10** Detect mode SHALL NOT fire mapped actions while active (it only
  observes/reports).
- **FR-11** The detected number SHALL be usable to create a mapping directly.

### 5.5 Mapping engine
- **FR-12** The app SHALL maintain a set of mappings of the form
  `{ input → action }`.
- **FR-13** When **Enabled** and an incoming event matches a mapped input, the app
  SHALL perform the mapped action and **suppress** the original event (return
  `nil` from the tap callback) so the input is remapped, not augmented.
- **FR-14** Unmapped inputs SHALL pass through unchanged.
- **FR-15** The app SHALL support, at minimum, the actions listed in §3.1.

### 5.6 Persistence
- **FR-16** Mappings and settings SHALL persist to
  `~/Library/Application Support/MouseMapper/config.json`.
- **FR-17** On launch the app SHALL load existing config; a missing/invalid config
  SHALL fall back to safe defaults (no left/right remaps).

### 5.7 Launch at login
- **FR-18** The app SHALL offer a Launch-at-Login toggle backed by a LaunchAgent
  plist in `~/Library/LaunchAgents/`.
- **FR-19** Install/uninstall scripts SHALL be provided to register/remove the
  LaunchAgent and (optionally) the app.

---

## 6. Inputs & Actions Reference

### 6.1 Intercepted event types
| Input | CGEventType | Notes |
|---|---|---|
| Side buttons | `otherMouseDown` | button number ≥ 3 (confirm via detect) |
| Middle / wheel click | `otherMouseDown` | button number 2 |
| Left click | `leftMouseDown` | guarded (§8) |
| Right click | `rightMouseDown` | guarded (§8) |
| Scroll | `scrollWheel` | conservative/experimental (§6.4) |

### 6.2 Button number identification
Read via `event.getIntegerValueField(.mouseEventButtonNumber)`.
0 = left, 1 = right, 2 = middle, 3+ = additional buttons.

### 6.3 Action trigger strategy
- Default: launch system gesture via the most robust mechanism available.
  Primary candidate: `/usr/bin/open -a "Mission Control"` and equivalents.
- The action layer SHALL be implemented as a **swappable enum** so the trigger
  mechanism (subprocess vs synthesized keystroke vs private `CoreDock` API) can be
  changed without rewiring the engine.

### 6.4 Scroll handling (v1 conservative)
- v1 treats scroll as a mappable trigger (e.g. detect direction) but does NOT
  perform full gesture synthesis. Labeled experimental in the UI.

---

## 7. Non-Functional Requirements

- **NFR-1 (Latency):** A mapped action SHALL fire with no perceptible delay on
  button press (target < ~50 ms perceived).
- **NFR-2 (Footprint):** Idle CPU SHALL be negligible; the event-tap callback must
  be lightweight and must not block the run loop.
- **NFR-3 (No dependencies):** No third-party libraries or apps. System frameworks
  only (AppKit, SwiftUI, CoreGraphics, ServiceManagement).
- **NFR-4 (Self-compiled):** Buildable from source via a documented build script.
- **NFR-5 (Reversibility):** Quitting the app SHALL always restore native behavior;
  no persistent system modification.
- **NFR-6 (Stability):** If the tap is disabled by the system (timeout/user input
  events), the app SHALL detect `tapDisabledByTimeout` / `tapDisabledByUserInput`
  and re-enable it.
- **NFR-7 (No network / zero exfiltration):** The app SHALL make **no network
  connections** of any kind — no telemetry, analytics, accounts, auto-update, or
  remote calls. It links no networking frameworks and opens no sockets. This is the
  core trust guarantee: an app holding Accessibility + Input Monitoring permission
  can observe every click and keystroke, so it MUST be auditable and provably
  offline. Captured input events are used only to evaluate mappings in-process and
  are never logged to disk or transmitted.

---

## 8. Safety Requirements

- **SR-1** Left-click remapping SHALL be disabled by default and require explicit
  user confirmation to enable, to prevent the user locking themselves out.
- **SR-2** The Enabled toggle and Quit SHALL remain reachable (e.g. via menu and a
  bindable keyboard escape hatch) even if click remaps misbehave.
- **SR-3** Invalid or dangerous mapping combinations SHALL be rejected or warned.

---

## 9. Architecture (MVVM + Service layer)

The app uses **MVVM**, the idiomatic pattern for SwiftUI, with a dedicated
**Service layer** for the parts that are inherently AppKit/CoreGraphics and cannot
be pure SwiftUI (the C-function-pointer event tap and the `NSStatusItem`).

```
┌─────────────────────────────────────────────────────────────┐
│  View (SwiftUI / AppKit)                                      │
│    • MenuBarView / status item menu                           │
│    • Permission prompt view, mapping/settings UI              │
└───────────────▲───────────────────────────────────────────────┘
                │ bindings (@Observable / @Published)
┌───────────────┴───────────────────────────────────────────────┐
│  ViewModel                                                     │
│    • AppViewModel: enabled state, detect state                 │
│    • MappingViewModel: input→action mappings, validation       │
└───────────────▲───────────────────────────────────────────────┘
                │ calls / callbacks
┌───────────────┴───────────────────────────────────────────────┐
│  Service / Model layer (no UI)                                 │
│    • EventTapService: CGEventTap lifecycle, callback,          │
│      enable/disable, tap-disabled recovery                     │
│    • ActionRunner: executes a MappingAction (swappable enum)   │
│    • PermissionService: Accessibility (AXIsProcessTrusted)     │
│    • ConfigStore: load/save config.json                        │
│    • LoginItemService: LaunchAgent / ServiceManagement         │
│  Models: MouseInput, MappingAction, Mapping, AppConfig         │
└────────────────────────────────────────────────────────────────┘
```

### 9.1 Layer responsibilities
- **Models** — plain `Codable` value types (`MouseInput`, `MappingAction`,
  `Mapping`, `AppConfig`). No logic beyond serialization.
- **Services** — side-effecting, testable in isolation, no SwiftUI imports.
- **ViewModels** — observable state; translate user intent into service calls;
  hold no `CGEvent` types directly.
- **Views** — declarative; no business logic.

### 9.2 Event-tap nuance
The `CGEventTap` callback is a C function pointer and cannot capture Swift context
directly. The `EventTapService` SHALL pass an opaque `userInfo` pointer (e.g. to
itself) and route events from the static callback back into the service, which then
consults the current mappings and `enabled` flag.

---

## 10. Project Structure (planned)

```
mousemapper/
├── docs/
│   └── FRD.md                  ← this document
├── CLAUDE.md                   ← points here
├── Sources/
│   ├── App/                    ← entry point, AppDelegate, status item
│   ├── Views/                  ← SwiftUI views
│   ├── ViewModels/
│   ├── Services/               ← EventTapService, ActionRunner, etc.
│   └── Models/
├── scripts/
│   ├── build.sh                ← swiftc/swift build + ad-hoc codesign
│   ├── install.sh              ← LaunchAgent install
│   └── uninstall.sh
└── README.md
```

> The decision between Swift Package Manager and a flat `swiftc` build script is
> deferred to the build-tooling step; whichever is chosen MUST produce a stable,
> ad-hoc-signed `MouseMapper.app` path so TCC permission persists.

---

## 11. Build & Run Order (implementation phases)

1. Scaffold app bundle + build script (ad-hoc signed `MouseMapper.app`).
2. Menu-bar UI shell + Accessibility permission flow (FR-1,2,3,6,7,8).
3. **Detect mode** — identify the M650 side-button number live (FR-9,10,11).
4. Event-tap engine + Mission Control action, swallowing original (FR-12,13,14).
5. Full action list + per-input mapping UI + config persistence (FR-15,16,17 + §8).
6. Launch-at-login + install/uninstall + README (FR-18,19).

---

## 12. Open Questions

- **OQ-1** Final trigger mechanism per action (subprocess `open -a` vs synthesized
  keystroke vs private `CoreDock`) — start with `open -a`, revisit for latency.
- **OQ-2** SwiftPM vs flat `swiftc` build — decide at phase 1.
- **OQ-3** Does the specific M650 expose its two side buttons as distinct numbers,
  or as one? Resolved empirically in phase 3 (detect mode).
- **OQ-4** Launch-at-login via modern `SMAppService` (macOS 13+) vs raw LaunchAgent
  plist — prefer `SMAppService` on macOS 26.

---

## 13. Acceptance Criteria (v1 "done")

- Pressing the configured M650 side button opens Mission Control reliably.
- Quitting the app fully restores native mouse behavior.
- Mappings persist across relaunches.
- The app guides the user through Accessibility permission on first run.
- Detect mode correctly reports button numbers.
- Launch-at-login works and can be toggled off.
- No third-party dependencies; builds from source via the documented script.
