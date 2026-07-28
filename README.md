# Vibe Widget

A personal macOS notch/menu-bar widget that monitors local Claude Code / Codex
sessions and what's playing, with a drag-and-drop file shelf.

See [PLAN.md](PLAN.md) for the full design and milestones.

## Status: Milestone M1 / M2 / M4 / M4.5

Working now:
- Lives *in* the notch. Collapsed, it's two small indicators either side of the camera
  housing; hover the notch and a panel springs down out of it.
- **Agents page** — live FSEvents watch on `~/.claude/projects/`, one row per session
  with a status dot: red = working, green = idle, gray = stale. Picks up sessions from
  any frontend, terminal *or* VS Code.
- **Now Playing page** — Spotify and Music, with artwork, a draggable scrubber,
  play/pause, next, previous, and a waveform that travels left to right on the beat
  while audio is playing.
- **Shelf page** — drag files onto the notch to park them, drag them back out anywhere.
  Each tile shows the file's actual contents, not a generic icon: an image shows the
  image, a PDF shows page one, an MP3 shows its cover art. Filename underneath, ✕ on
  hover to remove.
- Switch pages with the three buttons in the strip left of the notch.

### The shelf

Drag a file toward the notch and the panel drops open on the Shelf by itself — you can't
hover first when your hand is already holding something, so a drag arriving is what
triggers it. Let go anywhere over the panel, or straight onto the notch.

Files are **copied** into `~/Library/Application Support/VibeWidget/shelf/`, so the shelf
keeps working after you move or delete the original, and clearing the shelf never touches
your own files. It reloads from that folder on launch — whatever's parked stays parked
across restarts.

### The waveform

A wave travels left to right across the bars, one crest per beat, and the collapsed
indicator beside the notch runs the same wave in miniature.

The beat is a steady 120 BPM, **not** the song's tempo. Nothing local will tell us the
real one: Spotify's scripting dictionary has no tempo field, Music.app's `bpm` is a
user-editable ID3 tag that reads 0 on nearly every track, and the Spotify Web API's
audio-features endpoint needs OAuth and has been closed to new client IDs since November
2024. Reading the actual audio means ScreenCaptureKit and a Screen Recording prompt.

`Tempo` in [Waveform.swift](Sources/VibeWidget/Waveform.swift) is the seam — give it a
real BPM from any source and every wave in the app follows without touching the drawing
code. Play/pause is tracked honestly, and the animation stops outright when nothing plays.

If the page says "Nothing playing" while something clearly is, run with
`VIBEWIDGET_DEBUG=1` to print the underlying AppleScript error.

### Automation permission

The Now Playing page talks to Spotify and Music over Apple Events, so macOS asks for
Automation access the first time you open the page with one of them running. Deny it and
the page just reads "Nothing playing" — nothing else breaks. To get the prompt back:

```bash
tccutil reset AppleEvents
```

The app never launches a player: it checks whether one is already running before sending
anything.

## Build & run

From the terminal (works great inside VS Code's integrated terminal):

```bash
swift run
```

Then move the cursor to the notch — the panel drops down. Start or stop a Claude Code
session and watch the dots change. Quit with Ctrl-C in the terminal.

Just build without running:

```bash
swift build
```

## Open in Xcode (optional)

Xcode can open the package directly for the Run button and SwiftUI previews:

```bash
open Package.swift
```

## Dev workflow

Edit + drive Claude Code in **VS Code**; use **Xcode** only when you want the Run
button, SwiftUI previews, or code signing / entitlements (needed later for the
dictation and music tabs). Recommended VS Code extensions are in
`.vscode/extensions.json` (the Swift language extension + Claude Code).

## Project layout

```
Sources/VibeWidget/
  main.swift            - entry point, runs as an accessory app (no Dock icon)
  AppDelegate.swift     - thin shell around NotchController
  NotchController.swift - owns the panel, hover detection, expand/collapse state
  NotchGeometry.swift   - finds the real notch rect; sizes the hot zone + panel
  NotchPanel.swift      - the borderless window that draws over the menu bar
  NotchShape.swift      - square top corners, rounded bottom — the body that drops down
  ContentView.swift     - SwiftUI shell: collapsed indicators, top strip, tab switcher
  ActivityBars.swift    - the bouncing bars, on the Agents and Shelf indicators
  AgentsView.swift      - Agents page: the session list
  NowPlayingView.swift  - Now Playing page: artwork, scrubber, transport
  Waveform.swift        - Tempo seam + the travelling wave (Now Playing and collapsed)
  ShelfView.swift       - Shelf page: tiles, drop target, drag-out, shared drop plumbing
  ShelfStore.swift      - parked files on disk + QuickLook content thumbnails
  DropCatcher.swift     - tiny always-live window over the notch that catches a drag
  SessionStore.swift    - ObservableObject the UI binds to
  SessionWatcher.swift  - FSEvents watcher on ~/.claude/projects
  TranscriptScanner.swift - finds the newest transcript per project
  TranscriptParser.swift  - reads a transcript tail, infers status
  NowPlayingStore.swift - polls the players, publishes the current track + artwork
  NowPlaying.swift      - NowPlaying model + NowPlayingProvider protocol
  AppleScriptBridge.swift - one serial queue for all AppleScript, with a compile cache
  SpotifyProvider.swift   - Spotify read + transport (duration in ms)
  MusicAppProvider.swift  - Music read + transport (artwork as raw data)
  Models.swift          - SessionInfo + AgentStatus
  ClaudePaths.swift     - path to ~/.claude/projects
```
