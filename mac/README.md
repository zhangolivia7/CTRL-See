# CTRL-See for Mac

A menu bar clipboard history app. It listens for everything you copy, keeps it one click away, and learns what you copy over and over.

## What it does

- **Always listening.** Lives in the menu bar and records what you copy: text, images, files and videos (as references), SVG text, and Figma layers.
- **Frequent.** Anything you copy 3+ times moves into a "Frequent" section automatically, so the address or link you keep re-copying is always on top.
- **Pinned.** Pin anything you want to keep. "Clear history" never removes pinned items.
- **Search.** Instant search across your whole history.
- **Click to copy.** Clicking an item puts it back on your clipboard.

## Privacy

- Everything is stored locally in `~/Library/Application Support/CTRL-See/history.json` (readable only by you). Nothing leaves your Mac.
- Copies from password managers (1Password, Bitwarden, KeePassXC, Keychain, Dashlane, LastPass) are ignored, as is anything the source app marks as concealed or transient.
- Things that look like secrets are never saved: API keys, GitHub/AWS/Slack tokens, JWTs, private keys, and credit card numbers.

## Build and run

Requires macOS 13+ and Xcode (or the Swift toolchain).

```bash
cd mac
swift test          # run the unit tests
./build-app.sh      # builds build/CTRL-See.app (Apple Silicon + Intel)
open build/CTRL-See.app
```

The app has no Dock icon; look for the CtrlSee mark in the menu bar. Use the "Launch at login" checkbox in the popup to start it automatically.

## Distributing it publicly

`build-app.sh` ad-hoc signs the app, which is fine for running on your own Mac. Other people's Macs will show a Gatekeeper warning unless the app is signed with a Developer ID certificate and notarized (requires an Apple Developer account, $99/year). Until then, people can build it from source with the commands above.

## Roadmap

- Global hotkey to open the popup from anywhere
- OCR so screenshots are searchable (and can be checked for secrets)
- Search by meaning ("that flight confirmation")
- Context-aware suggestions based on the app you're in
- Paste as plain text, URL tracking-parameter cleanup, paste queue
