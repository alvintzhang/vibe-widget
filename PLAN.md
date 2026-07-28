# Vibe Widget — Build Plan

A personal macOS notch/menu-bar widget that monitors local Claude Code and Codex
sessions, with a second tab that monitors and controls whatever music/video is
playing. Built solo, for my own Mac first. Possibly published as a GitHub repo later.

Reference/inspiration: https://tryfetch.dev/ (macOS, $19.99, notch-based agent monitor).

---

## 1. Goal

One small always-on-top window near the notch that shows, at a glance:

- **Agents tab** — every running Claude Code / Codex session, its project, a human
  title, token usage, and a status color (idle / working / waiting for me).
- **Now Playing tab** (my fork) — what's currently playing, with basic transport
  controls (play/pause, skip, scrub) and room to do more later.
- **Shelf tab** (my fork) — a drag-and-drop file staging area. Drag files/images/text
  onto the widget to park them, then drag them back out onto any window later. Like
  Yoink/Dropover: a temporary holding spot so I can gather things from one place and
  drop them somewhere else without juggling Finder windows.

Local-only. No server, no account, no network calls in the core path.

---

## 2. Why this is buildable solo

Nothing here needs a backend or a team. Every feature maps onto a first-party Apple
framework or a plain file read. The real cost is **learning Swift/SwiftUI**, not the
architecture. I'm strong in Python and new to Swift — that's the thing to budget for.

---

## 3. Tech stack

| Concern            | Choice                                  | Notes |
|--------------------|-----------------------------------------|-------|
| Language           | Swift                                   | Required for native macOS UI. |
| UI                 | SwiftUI + a thin AppKit layer           | AppKit only for the borderless notch window. |
| Window             | `NSPanel` (non-activating, always-on-top) | The notch "widget" is just a borderless panel. |
| File watching      | `FSEventStream` (or `DispatchSource`)   | Watch `~/.claude/projects/` recursively. |
| JSON parsing       | `Codable`                               | Parse JSONL transcript lines. |
| Global hotkey      | `KeyboardShortcuts` (SPM package)        | For push-to-talk dictation. |
| Dictation          | `SFSpeechRecognizer` (on-device)        | No network. |
| Music read/control | ScriptingBridge / AppleScript per-app   | See §7 for the MediaRemote gotcha. |
| Notch UI helper    | Crib from DynamicNotchKit / NotchDrop   | Open-source references, MIT-ish. |
| Dependency mgmt    | Swift Package Manager                   | Built into Xcode. |

**Minimum target:** macOS 14 (Sonoma) or later. Decide once I check my own version.

---

## 3b. Dev workflow (VS Code + Xcode split)

Built as a Swift Package so the terminal is the build tool — ideal for VS Code.

- **Edit + Claude Code:** VS Code. Install the Swift extension (sourcekit-lsp) and the
  Claude Code extension (both recommended in `.vscode/extensions.json`).
- **Build/run:** `swift build` / `swift run` from VS Code's integrated terminal (also
  wired as VS Code tasks). No Xcode needed for the core loop.
- **Xcode is used only for:** the Run button, SwiftUI previews, and code signing /
  entitlements (needed later at M4 music / M5 dictation for the permission prompts).
  Open the package in Xcode with `open Package.swift` when you want those.
- Bonus: Claude Code sessions run *inside VS Code* write to `~/.claude/projects/` too,
  so this app monitors the very sessions building it.

## 4. Architecture

```
VibeWidget (SwiftUI App)
├── App entry (@main)          - owns the NSPanel, positions it under the notch
├── NotchWindow (AppKit)       - borderless, floating, non-activating panel
├── UI (SwiftUI)
│   ├── TabBar                 - Agents | Now Playing | Shelf
│   ├── AgentsView             - list of SessionRow (dot + title + tokens)
│   ├── NowPlayingView         - artwork + title/artist + transport controls
│   └── ShelfView              - grid of parked items; drop target + drag source
├── Agents domain
│   ├── SessionWatcher         - FSEvents on ~/.claude/projects/
│   ├── TranscriptParser       - reads JSONL tail, decodes lines
│   └── SessionState           - derives idle/working/waiting per session
├── Media domain
│   ├── NowPlayingProvider     - protocol
│   ├── MusicAppProvider       - ScriptingBridge -> Music.app
│   └── SpotifyProvider        - ScriptingBridge -> Spotify.app
└── Dictation
    ├── HotkeyManager          - hold ⌃⌥ to record
    └── SpeechTranscriber      - SFSpeechRecognizer, inserts text at cursor
```

Design rule: keep the two domains (agents, media) fully independent behind small
protocols so either can be worked on, tested, or ripped out without touching the other.

---

## 5. Data source — the Claude Code transcripts (verified on my machine)

- Root: `~/.claude/projects/`
- One directory per project, path-encoded: e.g. `-Users-alvinzhang-projects-cartography-game`
- One `.jsonl` file per session (UUID filename). The file with the most recent mtime
  that's still being appended to = a live session.
- Each line is a JSON object with a `type` field. Seen types include:
  `user`, `assistant`, `attachment`, `last-prompt`, `ai-title`, and more.
- Useful fields on lines: `cwd`, `gitBranch`, `slug`, `aiTitle`, `sessionId`,
  `timestamp`, `type`, and `message` (with `role`) on conversation turns.

**Status inference (first-pass rule, refine against real data):**

- Last substantive line is an `assistant` turn containing an unfinished tool call
  → **working** (red).
- Assistant turn ended by asking the user something / no tool running and awaiting
  input → **waiting** (yellow).
- User just replied or assistant idle with turn complete → **idle** (green).
- File mtime older than N minutes → **stale/ended**, drop from the list or grey it.

**Codex:** find its transcript location and write a second parser behind the same
`SessionState` interface. Claude Code first; Codex is a fast follow.

**Token usage:** pull from usage fields on assistant lines if present; otherwise
approximate or omit in v1.

---

## 6. Milestones

Each milestone is something I can run and see. Ship them in order.

### M0 — Environment ready (no code)
- Full Xcode installed, opens, can create+run a "Hello" macOS SwiftUI app.
- Apple ID added to Xcode for local signing.
- Confirm my macOS version → set the deployment target.
- **Done when:** a blank SwiftUI window launches from Xcode Run.

### M1 — The notch window ✅ DONE
- Borderless, transparent, always-on-top `NSPanel`. ✅
- Drops out of the physical notch on hover; collapses when the cursor leaves. ✅
- Shows live status dots. ✅ (see M2)
- **Done when:** a floating pill sits under the notch and stays above other apps. ✅
- Built as a Swift Package; `swift run` from the terminal, or `open Package.swift` in Xcode.

### M1.5 — Notch interaction model ✅ DONE
Reference: Notch Box. The widget is not a floating pill you drag around — it's part
of the notch.

- **Collapsed:** the black body sits exactly over the camera housing, so it's
  invisible. Two small indicators flank it inside the menu bar strip — a status dot +
  session count on the left, activity bars on the right that bounce while an agent
  is working.
- **Expanded:** cursor enters the notch → the body springs down into a 560×156 pt
  panel, flush to the top of the screen, square top corners, rounded bottom. Content
  is inset below the notch height so nothing hides under the camera.
- **Collapse:** cursor leaves the panel (plus 8 pt of slop).

Implementation notes worth remembering:
- Notch geometry comes from `NSScreen.auxiliaryTopLeftArea` / `auxiliaryTopRightArea`
  — the gap between the two menu-bar strips *is* the notch. On my machine: 185×32 pt
  at x 663–848 on a 1512×982 screen. Non-notch Macs get a synthesized 185 pt slot.
- The window never resizes. It's always the full expanded rect; only the SwiftUI
  content grows. Avoids fighting a window-resize animation against the spring.
- Window level is `.statusBar + 1` so the panel can draw *over* the menu bar.
- Hover is detected with global/local `NSEvent` mouse monitors, not a tracking area,
  because the collapsed panel sets `ignoresMouseEvents = true` so menu-bar clicks
  pass through — and a window ignoring mouse events gets no tracking callbacks.
  `ignoresMouseEvents` flips to false only while expanded, so buttons work.
- A 0.3 s timer runs *only while expanded* as a safety net for exits the monitors
  miss. No polling while idle.

### M2 — Live agent status (the spine) 🚧 FIRST PASS DONE
- `SessionWatcher` watches `~/.claude/projects/` with FSEvents. ✅
- `TranscriptParser` reads the tail of changed files. ✅
- Dot color reflects the real state of this session, updating live. ✅ (heuristic v1)
- **Done when:** starting/stopping a Claude Code run flips the dot in real time,
  including a session launched from VS Code.
- **Next:** refine the status heuristic in `TranscriptParser.inferStatus` against real
  transcripts (distinguish true "waiting on user" → yellow), add token usage.

### M3 — Session list
- Expand on hover/click into a list: per session show status dot, project name
  (from `cwd`/`slug`), title (`aiTitle`), and token usage if available.
- Handle multiple simultaneous sessions.
- **Done when:** two concurrent sessions both appear with correct independent state.

### M4 — Now Playing tab ✅ DONE
- Tab switcher lives in the top strip *left* of the notch (two SF Symbol buttons); the
  strip right of the notch holds a context label — session count on Agents, source name
  on Music. The centre of that strip is behind the camera housing, so nothing goes there.
- Layout matches the Notch Box reference: artwork square on the left (sized to the
  content height), title + subtitle, scrubber with elapsed / -remaining, transport row,
  and the activity bars on the right.
- **Done when:** playing in Spotify or Music shows live metadata and the buttons work. ✅

Implementation notes worth remembering:
- **AppleScript, not MediaRemote.** The private `MediaRemote` framework got locked down
  around macOS 15.4, so per-app AppleScript is the v1 path. `AppleScriptBridge` caches
  compiled `NSAppleScript`s and runs every one on a single serial queue — `NSAppleScript`
  is not thread-safe.
- Each read is one script returning a `~|~`-joined string, parsed in the provider.
  Spotify reports duration in **milliseconds**, Music in **seconds**.
- **`st` is a reserved word.** `set st to (player state as text)` is a *compile* error
  (-2741, "Expected expression but found st") because `st`/`nd`/`rd`/`th` are
  AppleScript's ordinal suffixes. Cost me the whole first version of both providers:
  the script never compiled, `run` returned nil, and the UI showed "Nothing playing" —
  identical to the app being closed. Use `playState` / `trk`, never two-letter names.
- Related: don't hand-write the long `a & "~|~" & b` return line with `¬` continuations.
  `AppleScriptBridge.join` emits it as one line from a Swift array instead.
- Set `VIBEWIDGET_DEBUG=1` to print script errors to stderr (each distinct code once).
  Without it a denied permission and a syntax error both look like silence.
- AppleScript formats reals with the *system* decimal separator, so "3,07" comes back on
  a comma locale. `AppleScriptBridge.number` normalizes before `Double()`.
- Always pre-check `NSWorkspace.shared.runningApplications` for the bundle ID before any
  `tell application` — otherwise the Apple Event **launches** the closed app.
- Artwork: Music returns `raw data of artwork 1` (local, so it shares the script queue);
  Spotify returns an https URL. That URL fetch is the one deliberate network call in the
  app, and it runs on a utility queue so a slow download can't stall a play/pause.
- Poll cadence is 0.6 s while the panel is open, 2.5 s while collapsed. If neither app is
  running the tick costs an `NSWorkspace` lookup and sends no Apple Events.
- The scrubber extrapolates position from the last sample inside a
  `TimelineView(.periodic(by: 0.2))`, so the playhead moves smoothly between polls.
- **Permission:** the first read triggers the Automation (TCC) prompt for Spotify/Music.
  Deny it and every script silently returns nothing — the page just reads "Nothing
  playing". Reset with `tccutil reset AppleEvents`.

### M4.5 — Shelf tab (drag-and-drop file staging) ✅ DONE
- Third tab: a horizontal row of "parked" items, each a content thumbnail plus its
  filename, with an ✕ on hover.
- **Drop in:** dropping files copies them into
  `~/Library/Application Support/VibeWidget/shelf/` and shows a thumbnail.
- **Drag out:** each tile is a drag source, so a parked file goes onto Finder, Mail, or
  a browser upload field like any other file.
- Clear individual items or empty the shelf.
- **Done when:** I can drag a file from Finder onto the widget, switch apps, and drag
  it back out into a different window. ✅

Implementation notes worth remembering:
- **You can't hover-to-open while already holding a file.** The collapsed panel sets
  `ignoresMouseEvents = true` so it doesn't eat menu-bar clicks — and a window that
  ignores mouse events is not a drag destination either. So the panel has to *open when
  a drag arrives*, which needs something live to notice it. `DropCatcher` is a
  notch-sized transparent `NSPanel` one level *below* the main panel: `draggingEntered`
  switches to the Shelf tab and expands. It accepts drops itself as a fallback, so
  letting go straight on the notch still works. It only covers the camera housing, so
  there's nothing underneath for it to block.
- **QuickLook, not `NSWorkspace.icon`.** `QLThumbnailGenerator` with
  `representationTypes: .all` renders the actual *contents* — the picture for a PNG,
  page one of a PDF, a poster frame for video, embedded cover art for an MP3 — and
  falls back to the file icon by itself. That's what makes bird.jpg show the bird.
- **One UUID directory per item.** Files are copied to `shelf/<uuid>/<original name>`
  rather than flattened into one folder, so two files called `screenshot.png` don't
  collide and dragging back out hands over the real name, not `screenshot-2.png`.
  Copying (not referencing) means the shelf survives the original being moved or
  deleted, and emptying the shelf never touches your files. The shelf reloads from
  disk on launch — it's just whatever is in that directory.
- The pasteboard hands over a file URL as **bytes**, so it's
  `URL(dataRepresentation:relativeTo:)` on the result of `loadDataRepresentation`,
  not a path string.
- `ShelfStore` is `@MainActor`, which cascaded: `NotchController`, `AppDelegate`, and
  the top-level code in `main.swift` all had to say they're on the main actor too
  (`MainActor.assumeIsolated` for the last one, since top-level code isn't isolated
  under the Swift 5 language mode).

### M5 — Dictation
- Global hold-to-talk hotkey (⌃⌥).
- On release, transcribe with on-device `SFSpeechRecognizer` and insert at the
  cursor in the frontmost app.
- **Done when:** I can hold the hotkey, speak, and text lands in any text field.

### M6 — Polish + package
- Launch at login, preferences, app icon.
- Codex parser.
- Decide distribution (see §9).

---

## 7. The Now Playing tab — design + the real gotcha

**What I want:** a universal "what's playing anywhere" view (Spotify, Music, browser
audio) with controls, and hooks to do more later (lyrics, scrobble, notes on a track,
auto-pause when an agent needs input, etc.).

**The gotcha:** the clean universal API was Apple's *private* `MediaRemote`
framework (`MRMediaRemoteGetNowPlayingInfo`). Apple restricted it for third-party
apps around **macOS 15.4**, so the universal path is unreliable on current OS.

**Chosen approach for v1:** per-app via ScriptingBridge/AppleScript.
- **Music.app** and **Spotify.app**: full read + control, reliable, no private API.
  Covers the majority of real listening.
- **Browser audio (YouTube, etc.):** no clean local API. Defer. Options later: a
  small browser extension, or revisit MediaRemote if I stay on an OS where it works
  and accept it may break on updates (fine for personal, blocks App Store).

Requires the **Automation** permission (macOS will prompt the first time the app
controls Music/Spotify).

---

## 8. Dictation

- Trigger: `KeyboardShortcuts` SPM package for a reliable global hotkey.
- Engine: `SFSpeechRecognizer` with `requiresOnDeviceRecognition = true`.
- Insert text: paste or synthesize keystrokes into the frontmost app — needs the
  **Accessibility** permission.
- Requires **Speech Recognition** + **Microphone** permissions.

---

## 9. Distribution

Three tiers, decide later:

1. **Personal only** — run from Xcode or export a signed `.app` for myself. Simplest.
   Private APIs allowed. No notarization strictly needed for my own machine.
2. **GitHub repo** — others build it themselves, or I distribute a notarized `.app`
   / DMG. Needs an Apple Developer account ($99/yr) for notarization so it opens
   without Gatekeeper warnings. Private APIs still technically allowed but frowned on.
3. **Mac App Store** — strictest. **No private APIs at all.** Would force the
   per-app ScriptingBridge route and full sandboxing. Only if I ever want to sell it.

Start at tier 1. It costs nothing and unblocks everything.

---

## 10. Risks & gotchas

- **Swift learning curve** — the dominant cost. Mitigate by shipping M1→M2 small.
- **MediaRemote lockdown (15.4+)** — handled by choosing per-app control for v1.
- **Reading my own transcript** — the watcher will see the file of the very session
  driving it. Fine, but avoid feedback loops in any "reply inline" feature.
- **Permission fatigue** — Accessibility, Automation, Speech, Mic all prompt. Document
  them; add a first-run screen that explains each.
- **Transcript schema drift** — Claude Code's JSONL format can change between
  versions. Parse defensively; never crash on an unknown `type`.
- **Inline reply robustness** — writing back into a live session is the fiddliest
  feature. Treat as post-v1; monitoring is the core value.

---

## 11. Skills gap (I already know some Swift/SwiftUI)

I've built a SwiftUI app before (MIT project), so Swift fundamentals and basic
SwiftUI (`View`, `@State`, `List`) are not the gap. The genuinely new pieces for
this project, in order of payoff:

1. **AppKit `NSPanel`** — borderless, non-activating, always-on-top window. SwiftUI
   apps don't hand you this by default; you drop to AppKit for the notch window.
2. **`FSEventStream`** — watching `~/.claude/projects/` recursively for changes.
3. **ScriptingBridge / AppleScript** — reading + controlling Music.app and Spotify.
4. **`SFSpeechRecognizer`** on-device + a global hotkey (`KeyboardShortcuts` SPM).
5. Refreshers as needed: `Codable` for the JSONL, `@MainActor` for UI updates.

I can lean on my existing SwiftUI knowledge for the views; the above is the new surface.

---

## 12. Open decisions (resolve as we go)

- [x] App name: **Vibe Widget**. One word — `VibeWidget` — wherever a name can't have a
      space: the SPM target, the binary, `dev.vibewidget.*` queue labels,
      `VIBEWIDGET_DEBUG`, and `~/Library/Application Support/VibeWidget/`.
- [ ] macOS deployment target (after checking my version).
- [ ] Codex transcript location + schema.
- [ ] Whether to attempt inline replies in v1 or defer.
- [ ] Distribution tier when it's ready to share.

---

## 13. Immediate next actions

See the companion checklist. Short version: install full Xcode, add Apple ID, confirm
macOS version, start the SwiftUI tutorial, then I scaffold the M1 project.
