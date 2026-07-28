# FetchClone

A personal macOS notch/menu-bar widget that monitors local Claude Code / Codex
sessions and what's playing, plus (planned) a drag-and-drop file shelf.

See [PLAN.md](PLAN.md) for the full design and milestones.

## Status: Milestone M1 / M2 / M4

Working now:
- Lives *in* the notch. Collapsed, it's two small indicators either side of the camera
  housing; hover the notch and a panel springs down out of it.
- **Agents page** — live FSEvents watch on `~/.claude/projects/`, one row per session
  with a status dot: red = working, green = idle, gray = stale. Picks up sessions from
  any frontend, terminal *or* VS Code.
- **Now Playing page** — Spotify and Music, with artwork, a draggable scrubber, and
  play/pause, next, previous.
- Switch pages with the two buttons in the strip left of the notch.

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

## Git workflow

`main` is only ever a build that ran. Everything else happens on a branch:

```bash
git switch -c feat/shelf-tab      # one branch per piece of work
swift build                       # never commit a branch that doesn't build
git push -u origin feat/shelf-tab
gh pr create                      # read the diff, then merge on GitHub
```

Branch prefixes match the commit types: `feat/`, `fix/`, `refactor/`, `docs/`, `chore/`.
Commits are conventional — `type(scope): short description`.

If something goes wrong, the branch is the undo button. `git switch main` puts you back
on the last known-good state; delete the branch and nothing was lost.

A `pre-push` hook in `.githooks/` refuses direct pushes to `main` and any force push.
It's enabled in this clone already; after a fresh clone, turn it on with:

```bash
git config core.hooksPath .githooks
```

## Project layout

```
Sources/FetchClone/
  main.swift            - entry point, runs as an accessory app (no Dock icon)
  AppDelegate.swift     - thin shell around NotchController
  NotchController.swift - owns the panel, hover detection, expand/collapse state
  NotchGeometry.swift   - finds the real notch rect; sizes the hot zone + panel
  NotchPanel.swift      - the borderless window that draws over the menu bar
  NotchShape.swift      - square top corners, rounded bottom — the body that drops down
  ContentView.swift     - SwiftUI shell: collapsed indicators, top strip, tab switcher
  ActivityBars.swift    - the bouncing bars, shared by both pages
  AgentsView.swift      - Agents page: the session list
  NowPlayingView.swift  - Now Playing page: artwork, scrubber, transport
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
