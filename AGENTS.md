# AGENTS.md

Mirror of CLAUDE.md — keep identical.

Fast-path context for Claude Code. Full human-oriented docs:
[docs/](docs/). `AGENTS.md` mirrors this file; both are kept in step.

## Key principle

> Songs I pick are on my phone and play reliably, offline, with the screen locked.

Playback and offline reliability beat features. Anything that does not
make downloading, storing or playing a song more dependable (social,
recommendations, a public release) is cut. Accounts are limited to what storage needs:
open signup with per-user storage ([ADR-0012](docs/tech/decisions.md)), anyone with a
verified Google or Apple identity gets their own library within quotas, Alex is the owner
(exempt from quotas; the API token is his, for scripts). Offline playback never depends on sign-in.

## Product

Electrophone: an iOS app (owner: Alex; distributed via TestFlight internal testing only), an Android app (Google Play internal testing) and a web UI
open to anyone with a Google or Apple sign-in, each user with their own library and storage on
Alex's server (ADR-0012). Search YouTube (or paste a YouTube or SoundCloud track
link), download a song's audio through a private server (the web UI saves a catalog entry first, then fetches its audio with "Download to server" or Auto-download and streams it), keep it in an on-device library (or, on iOS when signed in, stream it from the server without downloading; [ADR-0052](docs/tech/decisions.md), [task-0128](docs/tasks/task-0128.md), in TestFlight build 202612231716, not tested on a device), play it with background
audio and lock-screen controls. No monetization. Downloading may violate
YouTube's ToS; the app is not for distribution.
The web UI's public read-only view (the owner's library, per-IP limits; [ADR-0018](docs/tech/decisions.md)) is off by default: signed-out visitors get a sign-in screen; signed-in users get their own library.

A native macOS app (`ElectrophoneMac`, task-0047, ADR-0029, [spec](docs/specs/macos-gui.md)) is built from native SwiftUI pages (about 8,000 lines in `ios/MacSources`, sharing `PlayerService` and `LibraryStore` with the iPhone app) that follow the web GUI's layout: Library, Playback, Add/Edit, Settings, Playlists (placeholder), Genres map, Song stats, Music theory and a visualizer (Mirrored spectrum, Ring); it streams from the server and downloads no audio to the Mac. Status: builds, not tested with a real account or seen on a real UI; no icon; visualizer tap unverified on the real stream (needs Range support on `/files`).

An Android app is built in source, is on Google Play internal testing (1.0, versionCode up to 6, 2026-11-12), runs on an Android 15 emulator (2026-11-16) and signs in with Google on a phone ([ADR-0051](docs/tech/decisions.md) accepted 2026-11-11, task-0127, [spec](docs/specs/android.md), [android/README.md](android/README.md)): native Kotlin and Jetpack Compose in `android/` (Gradle 9, AGP 9, SDK 37), screens Library (with Albums and Download album), Now playing, Add/Edit and Settings modelled on the iOS app, downloads on the device through the iOS client-paced flow run by WorkManager, Media3 playback behind the lock screen, Google sign-in with the web client id, release by `scripts/build-android-release.sh` (signed bundle and APK); debug builds and JVM tests pass, screens, the icon, locked-screen playback and media keys were checked on the emulator (task-0127 Progress 2026-11-16); open: the AND-101 checklist on a phone, silent token renewal, Albums on a device. Generated, never hand-edited: `android/.../ui/DesignTokens.kt` (`scripts/sync-design-system.py`) and `android/.../ui/icons/Icons.kt` (`scripts/export-android-icons.mjs`).

Songs carry an optional version (remix, cover, mashup, live, ...) with its own credits: [concept](docs/product/concept-songs-versions-and-credits.md), ADR-0024 (deployed) and ADR-0025 (data model v2, planned, task-0043).

Catalog and audio are separate ([ADR-0010](docs/tech/decisions.md), server side done): the catalog (metadata: YouTube and SoundCloud links; in git) lists every song, audio is fetched on demand (state none/server/phone). Adding on the web saves metadata only (with Auto-download on, the Add dialog then asks for the audio too); audio reaches the server when the web ("Download to server", Auto-download) or the iOS app asks for it, and the web streams it. The Library has a Drafts list (switch "Songs | Drafts N"; [ADR-0032](docs/tech/decisions.md), deployed): the owner and signed-in users paste "Artist - Title" lines and links and keep them per user in `drafts.json` (not in `library.json`; guests get none), then "Add to Library" through the Add dialog. Add and Edit use one shared song form with Title, Artist and Remix token pills on both platforms. Spotify is not used for now. See [concept](docs/product/concept-catalog-and-audio.md).

## Tech stack

`android/` — Kotlin and Compose app (above). `ios/` — SwiftUI app (iOS 17, XcodeGen `project.yml`, AVPlayer; second target `ElectrophoneMac` for macOS 14 in `ios/MacSources/`, sharing `ios/Sources/`; open: no Mac icon, Google client id for Mac, share link, song info and Genres map rework not built; explicit schemes `AudioPlayer` and `ElectrophoneMac`). `server/` —
FastAPI wrapper around `yt-dlp` (Python 3.11+), run on the home server `perkunas` behind a Cloudflare
Tunnel (live at https://electrophone.cc, LXC 106 `tools`, deploy runbook [docs/tech/deploy.md](docs/tech/deploy.md); Tailscale is not used) with Apple/Google sign-in in the apps and the web UI (open signup,
per-user storage; the owner's `X-API-Token` stays server-side for scripts); see [docs/tech/decisions.md](docs/tech/decisions.md). Web UI in `web/`.
Status 2026-10-15: the server and web UI are live at https://electrophone.cc (perkunas LXC `tools`; `scripts/deploy.sh`, `scripts/check.sh`; what shipped: [docs/CHANGELOG.md](docs/CHANGELOG.md)). The iOS app (a left menu drawer, no tab bar, with Library, Now playing, Playlists (real playlists, task-0058 phase 4), Statistics, Tools (Live BPM from the microphone, metronome; task-0113, not tested on a device) and Settings, a Library "Songs | Albums" switch with an album screen and Download album (task-0120 phases 4 and 5, not tested on a device), Add as a sheet; shared song form; Electrophone look, task-0005; signed out it keeps a local library only, no guest mode, and can add from a link anonymously) is on internal
TestFlight (build 202612231716 uploaded 2026-12-23, processed; it adds streaming (ADR-0052) and Settings > What's New, not tested on a device; build 20261038 added playback resume, shuffle, background downloads, Playlists, Albums, library reliability, the UI/UX and HIG fixes (audit H and N), the offline check and the render-jitter fix); its server flows are not yet tested on a device; check script and server tests pass (server about 99% line coverage, web about 96%, measured manually; module structure: ADR-0017). Web pages: Library, Playback, Playlists (flat saved playlists, signed-in users; task-0058), Genres map, Song stats, Music theory, Settings; Playback has the visualizer (Mirrored spectrum, Ring, Terrain; [visualizer spec](docs/specs/visualizer.md)) and share links ([share spec](docs/specs/share.md)); "Identify from audio" (AcoustID, Discogs) is implemented but needs `ACOUSTID_API_KEY`, `DISCOGS_TOKEN` and `fpcalc` on the server ([deploy](docs/tech/deploy.md#identification-keys)). A standalone static Studio site (Analyze and Synthesize, no sign-in) is live at https://studio.electrophone.cc on Cloudflare Pages (`studio/`, `scripts/deploy-studio.sh`; ADR-0049, [deploy](docs/tech/deploy.md#studio-site)); the main app's Studio page is Modify only (the Analyze and Synthesize tabs were removed, owner decision GU1), links to the site and redirects the old `#/studio/tools` and `#/studio/simple` there (task-0114 phase 3).

## Design: single source of truth

The look is defined ONLY in the "Electrophone" Design System artifact on claude.ai
([docs/brand/README.md](docs/brand/README.md) has the link and workflow). Its `tokens.json` is
committed at `docs/brand/tokens.json`; `scripts/sync-design-system.py` generates
`ios/Sources/DesignTokens.swift` and `web/tokens.css` from it. Never hand-edit the generated
files or invent a colour, size or radius in code: change the system, re-export, re-run the script.
Screens: the "Electrophone Screens" Design artifact (same README). ADR-0009.

## Working in a shared checkout

Several sessions may work in this one checkout at once:

- Run `git status` first; files already modified or untracked belong
  to other work — never edit, stage or commit them.
- Stage explicit paths only (`git add <file>`), never `git add -A`
  or `git add .`.
- Never `git stash pop` / `apply` blindly — an old, unrelated stash
  may sit in the list.
- Pushing commits to `origin/main` of this repo is pre-approved by the
  owner (2026-10-13); never force-push, never push another repo without
  asking.

## Studio release notes

Feature notes (released, in progress, planned) for the Studio go ONLY into `web/js/studio-features.js` (studio.electrophone.cc, Help > Features), never into the main app's Features list; tag Studio tasks `studio` and commit them as `feat(studio): ...`.

## Docs change with code

A change that makes a doc wrong fixes that doc in the same commit.
Task-file updates ship with the work they describe
([docs/tasks/README.md](docs/tasks/README.md)).

## Repo

[alexisayenko/project-audioplayer](https://github.com/alexisayenko/project-audioplayer)
(public — consider making it private).

## Where to look for more

- [README.md](README.md) — repo entry point + structure
- [docs/README.md](docs/README.md) — docs subtree map
- [docs/tech/ci-cd.md](docs/tech/ci-cd.md) — CI/CD playbook
- [docs/tech/architecture.md](docs/tech/architecture.md) — server/app design, setup, TestFlight
- [docs/product/ux-preferences.md](docs/product/ux-preferences.md) — Alex's UI/UX rulebook; read before any UI work
