# CLAUDE.md

Flutter app (Android + iOS + web) for Israeli driving learners. Hebrew, RTL. See README.md for structure and how to run.

## Standing rules (from the owner, Ofir)

- **`reviewed` is Ofir's.** Only Ofir sets a scenario's `reviewed` to `true`, after a licensed driving instructor approves it. Never change it yourself.
- **No invented law or source.** Do not make up a traffic rule, section number, statistic or source. Anything you are not sure of is marked `לבדיקת מורה` (for instructor review).
- **No promises on screen for things that don't exist yet.** Every claim in the UI (features, explanations, notifications, prices, counts) must be true in the current build.
- **No store publishing, no final app id** without Ofir's explicit approval. `app.sivuv.sivuv` is a placeholder.
- **Official theory questions stay verbatim.** `assets/questions/bank_he.json` comes from data.gov.il via `tool/import_bank.dart`; don't reword questions or answers.
- **No new scenarios** until demand measurement (PostHog) works on the live site.

## How to work

- Verify an issue in the code before fixing it. One PR per item.
- Before opening a PR, have a fresh reviewer (no prior context) run `flutter analyze` and `flutter test`, play the web build at phone size (390x844) as a 17-year-old learner, and list any on-screen promise the app doesn't keep. Up to 3 rounds.
- Several sessions push to this repo: check `git ls-remote` and open PRs before naming a branch.
- Flutter 3.50: Material lives in `package:material_ui/material_ui.dart`.
- Web build loads CanvasKit locally (`web/flutter_bootstrap.js`).
- Live site: `/driving-app/` is what users see (2 free scenarios, paywall, analytics when `POSTHOG_KEY` is set). `/driving-app/preview/` unlocks everything, no analytics.
