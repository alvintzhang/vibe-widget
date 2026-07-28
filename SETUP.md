# Meantime Checklist — before I scaffold the app

Environment is basically ready (Xcode 16.2 installed, macOS 26.5.1). These are the
things for *you* to do; each is small. Do them in order.

## Step 1 — Confirm Xcode opens (2 min)
- [ ] Open Xcode from Applications. Let it finish any "installing components" prompt.
- [ ] If it asks to install additional components, say yes.

## Step 2 — Add your Apple ID for signing (3 min)
Needed so you can Run apps on your own Mac. A free Apple ID is enough — no paid
Developer account until/unless you distribute.
- [ ] Xcode → Settings (⌘,) → Accounts → "+" → Apple ID → sign in.

## Step 3 — Prove the build loop with Hello World (10 min) [this is milestone M0]
- [ ] File → New → Project → macOS → App.
- [ ] Product name: `HelloTest`. Interface: **SwiftUI**. Language: **Swift**. Uncheck tests.
- [ ] Save it in `~/projects/` (anywhere, it's throwaway).
- [ ] Press the ▶ Run button. A window with "Hello, world!" should appear.
- [ ] If it runs: you're unblocked. Delete the project or keep it as a sandbox.

## Step 4 — Skim the new-to-you APIs (I already know some Swift/SwiftUI)
Swift basics and SwiftUI views aren't the gap (I've shipped a SwiftUI app). The new
surface is macOS-specific. Skim Apple docs / a short example for each so it's familiar:
- [ ] `NSPanel` + window levels — the borderless always-on-top notch window.
- [ ] `FSEventStream` — watching a directory tree for changes.
- [ ] SwiftUI `.draggable` / `.dropDestination` (and `NSItemProvider`) — the file shelf.
- [ ] ScriptingBridge basics — controlling Music.app / Spotify from Swift.
- [ ] `SFSpeechRecognizer` on-device — dictation.
No need to study these deeply now; just know they exist and what they're for.

## Step 5 — Eyeball a real transcript yourself (5 min)
Get a feel for the data the app will parse. Run this in Terminal:
```bash
f=$(ls -t ~/.claude/projects/*/*.jsonl | head -1)
echo "Newest session: $f"
tail -5 "$f" | python3 -m json.tool 2>/dev/null || tail -5 "$f"
```
- [ ] Look at the `type` field on each line and the `cwd` / `aiTitle` fields.
      This is exactly what the status logic keys off of.

## Step 6 — (Optional) Update Xcode
- [ ] App Store → check for Xcode update → install the latest for the newest macOS SDK.
      Not required to start; do it when convenient.

## Decisions to have an answer for (I'll ask before scaffolding)
- [x] App name: **Vibe Widget** (`VibeWidget` as the SPM target and everywhere a name
      has to be one word).
- [ ] Keep the repo at `~/projects/fetch-clone`? Directory and GitHub repo still carry
      the old working name.

When steps 1–3 are done, tell me and I'll scaffold Milestone M1 (the notch window
with a live status dot) as a real Xcode project you open and Run.
