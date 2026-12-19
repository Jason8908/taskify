# Taskify

Taskify is a native macOS app for tasks, reminders, calendar planning, and notes. It runs locally on your Mac and stores all data in a SQLite database at `~/Library/Application Support/Taskify/taskify.sqlite`. It requires no account and does not collect telemetry or sync to the cloud.

## Requirements

- macOS 15 (Sequoia) or newer
- Swift 6.4 or newer when building from source

## Install from a release

1. Download `Taskify-<version>-arm64.zip` from the [Releases](https://github.com/Jason8908/taskify/releases) page.
2. Unzip the archive and move `Taskify.app` into `/Applications`.
3. Clear the macOS quarantine attribute so Gatekeeper lets the app open. Release builds are ad-hoc signed rather than Apple notarized:

   ```bash
   xattr -cr /Applications/Taskify.app
   ```

   If you prefer not to use Terminal, try opening Taskify once, then open System Settings > Privacy & Security and click Open Anyway.

## Keyboard shortcuts

Press `⌘/` anywhere in the app to view the full list. Common shortcuts:

- `⌘1` to `⌘4`: switch between Today, Calendar, Tasks, and Notes
- `⌘N`: new task
- `⇧⌘R`: new reminder
- `⇧⌘N`: new note
- `⌃⌘S`: toggle the sidebar

## Build from source

Clone the repository and build the `.app` bundle:

```bash
git clone https://github.com/Jason8908/taskify.git
cd taskify
./scripts/bundle-app.sh --release
open .build/Taskify.app
```

During development, you can also run `swift run`, though macOS reminder notifications only work in the bundled `.app`.

Run the test suite with:

```bash
swift test
```

## Create a release

Verify the build, tests, version stamp, and zip archive locally before publishing:

```bash
./scripts/release.sh v0.1.0 --dry-run
```

Tag, push `main`, and publish the archive and checksum to GitHub Releases:

```bash
./scripts/release.sh v0.1.0
```

## License

MIT. See [LICENSE](LICENSE).
