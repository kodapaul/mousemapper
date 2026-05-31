# MouseMapper

A tiny macOS menu-bar app that remaps your mouse's side buttons to things like Mission Control — without installing Logi Options+, BetterTouchTool, Karabiner, or any other heavy background app.

I have a Logitech M650 and just wanted the side button to open Mission Control. The catch: every remapper out there wants Accessibility permission — basically the ability to watch every click and keystroke you make — and most of them are closed-source, run multiple background processes, and phone home. Installing all that just to remap one button felt ridiculous (and a little sketchy).

So I wrote my own. It's about 13 MB, makes zero network calls, and you can read every line of what it does.

It works like a layer: while it's running, your mapped button does the new thing; quit it and your mouse instantly goes back to normal. Nothing on your system is permanently changed.

## What it does

- Lives in the menu bar, no dock icon
- **Left-click** the icon → set up mappings (hit "Detect", press your button, pick an action)
- **Right-click** the icon → quick menu (toggle on/off, glance at your mappings, quit)
- Map side / middle buttons to: Mission Control, App Exposé, Launchpad, Show Desktop, or move a Space left/right
- Toggle it off or quit to instantly restore normal mouse behavior
- Settings are saved to a plain JSON file at `~/Library/Application Support/MouseMapper/config.json`

## Why you might trust this over the alternatives

- **No network code at all** — it can't phone home because there's nothing in it that talks to the network
- **Nothing is logged** — your clicks are read in-memory to check for a match and that's it
- **It's all here** — read the source, it's small

## Requirements

- macOS 14 or later (built and tested on macOS 26, Apple Silicon)
- Xcode to build it

## Install

Clone the repo, then either run it from Xcode or build a `.dmg`.

```bash
git clone https://github.com/kodapaul/mousemapper.git
cd mousemapper
```

**Run from Xcode:**
1. Open `MouseMapper/MouseMapper.xcodeproj`
2. Press ⌘R

**Build a drag-to-install `.dmg`:**
```bash
./scripts/make-dmg.sh      # produces dist/MouseMapper.dmg
open dist/MouseMapper.dmg   # then drag MouseMapper.app to Applications
```

Heads up: the app is signed with a personal developer certificate but **not notarized**, so if you hand the `.dmg` to someone else, macOS Gatekeeper will grumble (they can right-click → Open to get past it). On your own machine it just works.

## First run

1. Launch MouseMapper — a mouse icon shows up in your menu bar.
2. It'll ask for **Accessibility** permission (System Settings → Privacy & Security → Accessibility). This is unavoidable for anything that reads mouse buttons — enable MouseMapper there, then click **Re-check** in the app.
3. Left-click the icon → **Detect Button** → press your side button → it shows the button number → pick an action → **Add**.
4. Press your button. Done.

## How it works (for the curious)

Under the hood it's a `CGEventTap` — macOS's mechanism for intercepting input events. When you press a button that's mapped, it runs the action and swallows the original event so the button *only* does the new thing. Unmapped buttons pass straight through untouched, and left/right click are never intercepted (so there's no way to lock yourself out).

The code is organized MVVM-style: plain data models, a service layer that owns the event tap / actions / persistence, a view model that ties it together, and a pure-AppKit menu-bar UI (no SwiftUI, which keeps the memory footprint tiny).

## Notes & limitations

- It matches by **button number**, not by device — so if you have two mice with a side button reporting the same number, the mapping applies to both. Per-device targeting would mean dropping into IOKit; not there yet.
- Scroll-wheel and left/right-click remapping aren't wired up (left out on purpose — remapping a primary click is a great way to make your mouse unusable).
- No launch-at-login yet; start it manually for now.

## License

Do whatever you want with it.
