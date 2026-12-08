# Time Tracker

A small native macOS app for freelance projects. Built with SwiftUI and AppKit, using the macOS system font (San Francisco) and the dark palette of Window Organizer. No account, network service, or third-party dependencies.

## Open the app

Open **Time Tracker** from `~/Documents/Codex/Applications`, or use the link beside this source folder. The `Time Tracker.app` link beside this source folder points to that same installed copy. This build targets Apple silicon Macs running macOS 13 or later and is locally signed. Find the current version in **Time Tracker → About Time Tracker** or the bottom **…** menu.

## Track a project

- **New Project** creates a separate project with an optional client or description.
- Use **Add Time** in a project header or in the menu bar. Duration starts at zero. The end time snaps to the nearest half hour, including the next hour or day.
- The project card shows recent entries, newest end time first. Scroll the two-and-a-half-row preview or select **See all sessions** for monthly history. The current month opens automatically. Select another month to expand it or export its entries as CSV.
- Use a row’s trash button to delete an entry after confirmation. The project menu includes editing, full-project export, and project deletion.
- Projects with the same client are grouped together. Click the client header to collapse or expand the group.

## Storage and export

Time entries are saved locally in `~/Library/Application Support/TimeTracker/projects.json`. Writes are atomic and retain the previous file as a backup. The footer menu includes **Show Data in Finder** and **Export All Time**. During an upgrade, unfinished sessions from older versions are finalized using their last saved checkpoint. Existing history and notes are preserved.

Monthly totals and exports group completed sessions by their start date in the Mac’s local time zone. CSV timestamps include UTC timezone information.

## Build and test

Requires the macOS Command Line Tools with Swift 6 or newer (the tests use Swift Testing). Open `Package.swift` in Xcode to work on the project, or run:

```sh
bash scripts/build.sh
bash scripts/test.sh
```

The build script creates a temporary app in `../../work/swift-build/package` and applies an ad hoc local signature. Set `TIME_TRACKER_BUILD_DIR` to change the build directory. Distribution to other Macs would need Developer ID signing and notarization.

To build for an Intel Mac (including a 2019 Mac) from either Intel or Apple silicon, run `TIME_TRACKER_ARCH=x86_64 bash scripts/build.sh`. This produces an Intel-only app targeting macOS 13 or later. Without this setting, the script builds for the current Mac's architecture. Build helpers run on the host architecture.

## Updates and source history

There is one everyday installation: `~/Documents/Codex/Applications/Time Tracker.app`. Each release has a version in `VERSION` and an increasing number in `BUILD_NUMBER`. Source changes are committed to this local Git repository, and verified releases are tagged `v<VERSION>`.

The public GitHub repository is [gschauz/time-tracker](https://github.com/gschauz/time-tracker). Source revisions were imported through the connected GitHub integration, retaining their file contents and commit messages. Imported commits have different IDs from the original local commits. Personal project data, time entries, and built app bundles are not included. Git command-line authentication is not configured on this Mac; repository updates can use the connected GitHub tools.

For a user-facing update, finish or cancel any editing form, increment the version/build files, run the appropriate checks, and commit the source changes. Then run:

```sh
bash scripts/update.sh
git tag "v$(cat VERSION)"
```

The updater builds and verifies a candidate before gracefully quitting the old app, which preserves saved time. It replaces the managed app in Documents/Codex/Applications, relaunches it, and checks the **running app’s** version, location, and saved-data load. Only after verification does it move obsolete installed/development/preview bundles to Trash, refresh the output link, and replace the downloadable ZIP. A failed launch/data-load verification restores the previous installation when available. It never force-quits the app or removes project data.

The build script alone does not update a running app. Follow `AGENTS.md` for the full release workflow. Older source versions stay in Git for rollback; older application bundles are not kept alongside the current app.

The automated tests cover independent timers, pause/resume accounting, stop semantics, day boundaries, checkpoint recovery, file round trips and backups, corrupt-file protection, manual entries, and CSV escaping.

To preview example projects without touching saved data:

```sh
open -n "$HOME/Documents/Codex/Applications/Time Tracker.app" --args --demo
```

Demo changes are kept in memory and discarded on quit. Quit the demo instance after previewing; do not use it for real tracking.
