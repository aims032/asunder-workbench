# Asunder V2 — Receiver

A radio receiver that belongs to the story's world. An iPhone app in Swift and SwiftUI; Android comes later as a port. See `CLAUDE.md` for the build brief and `docs/` for the design.

<!-- whats-new:start -->
## What's new

*Updated every evening by a scheduled task. The full history, in plain words, is in [CHANGELOG.md](CHANGELOG.md).*

- **Nov 26:** tune in to transmissions: each one has its own frequency, a LOCK lamp, and Bess prints it (#22).
- **Nov 26:** the scope gets a WAVEFORM · XY · PICTURE switch and keys with one big knob (#23).
- **Nov 26:** the scope's XY mode draws a figure from a stereo sound (#24, #25).
- **Nov 25:** the oscilloscope is on the bench: TV picture (#16), and the voice drawn as a wave (#20, #21).
- **Nov 23:** the printer types a transmission live, line by line (#15), on a cord board you drag plugs on (#14).
<!-- whats-new:end -->

## Layout

```
Asunder.xcodeproj/    The Xcode project. Open this.
Asunder/              The iPhone app: screens, audio engine, haptics, the bench.
                      (Synced folder: new .swift files here join the app automatically.)
AsunderCore/          Pure logic as a Swift package: band, clock, dial physics,
                      analyzer, scope, transmissions, and Tuning.swift (every feel number).
                      No UI or audio imports, so it's testable anywhere.
docs/                 Design docs (source of truth).
materials/            Poetry, channel maps. Reference only.
.github/workflows/    CI: runs the core tests and builds the iPhone app.
```

Why the split between "core" and "app": the rules every phone must compute identically (clock, wrap, week rule) live in the core, where they're tested without a phone. The app layer reads from it and makes sound and pictures. The core is also the part that carries over to Android later.

From Nov 19 to Dec 21, 2026 the app was written in React Native. It was ported back to Swift and removed; it's still in git history if it's ever needed.

## First run (on your Mac)

1. Install the current Xcode.
2. Open `Asunder.xcodeproj`. (If you had the old project open before Dec 21, close Xcode first, and delete its DerivedData folder if it acts up: Xcode → Settings → Locations → the arrow next to DerivedData.)
3. Click the **Asunder** project → **Asunder** target → **Signing & Capabilities**:
   - Team: pick your Apple Developer account.
   - Bundle Identifier: change `com.example.asunder` to something you own, e.g. `com.yourname.asunder`.
4. Plug in your iPhone, pick it as the run destination, press **⌘R**.
5. **⌘U** runs the AsunderCore tests.

From the terminal, the core tests also run with: `swift test --package-path AsunderCore`
