# Release

Per-release launch material. One release = one checklist task in
[`../tasks/`](../tasks/README.md) (`target: release-N`, where
release 1 is the first public release).

Current state: internal TestFlight only, group "Alex", builds 20261012,
20261013, 20261021, 20261022, 20261023, 20261024, 20261025, 20261026, 20261027 and 20261028 to 20261038, 202612231716 and 202612292300 uploaded; see [Uploaded builds](#uploaded-builds) and [ADR-0008](../tech/decisions.md) and
[`../tech/architecture.md`](../tech/architecture.md#testflight).
The files below are templates for a public release that is not planned.

## Uploaded builds

The build number comes from git (ADR-0008). [`../ios-builds.json`](../ios-builds.json)
is the log of uploads: `{build, date, commit}`, oldest first, where `commit`
is the one archived. Builds up to 20261038 had hand-set numbers (their
commits up to 20261034 are the version-bump commits).

## What's New entries

The app's Settings > What's New and the web Features page share one source:
`feat` commit subjects, plus hand-written entries in
[`../releases-map.json`](../releases-map.json) `items`, keyed by commit hash,
which replace a commit's subject (also to list a user-visible `fix`). The app
shows an entry when `ios` is among its `platforms`, or, without that key,
in the commit scope (`feat(ios)`, `feat(ios,web)`).
`scripts/gen-whats-new.py` (Python 3.11+) writes the bundled
`ios/Sources/whats-new.json`; never edit it by hand.

At release time:

1. Commit the features. To word an entry differently, or add one the commit
   scope does not give, add `"<hash>": [{"text": "...", "task": null,
   "platforms": ["ios"]}]` to `items`.
2. `python3 scripts/gen-whats-new.py`, commit `ios/Sources/whats-new.json`,
   then archive and upload ([steps](../tech/architecture.md#testflight)). Its
   newest entries have no build yet; the app heads them with its own number.
3. Add the upload to `ios-builds.json`, run the script again, commit both.

## What lives here

- **Launch checklist** — the release's checklist task, linked from
  here: [TODO: link to the release-1 checklist task].
- [`app-store-metadata.md`](app-store-metadata.md) — draft of the
  store listing fields.
- [`legal-draft.md`](legal-draft.md) — drafts of the privacy,
  terms, disclaimer and support pages.

## Rules

- Drafts are not published text; re-verify every answer against
  the build actually submitted.
- Mark unverified claims `TO CONFIRM` until checked.
- Per-release copies: when release 2 needs different answers,
  add `<name>-release-2.md` rather than overwriting history.
