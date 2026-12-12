# Master G – session handoff (11 Dec 2026)

Paste this file into the new session ("read docs/SESSION_HANDOFF.md and continue").

## Project basics
- App: Master G (Flutter), package `com.memorypuzzle.app`, folder `D:\gita\Games\puzzle_hub`, git repo `D:\gita\Games` (branch `main`, GitHub `adarshk47/Games`).
- Flutter: `D:\flutter\bin\flutter.bat`. Tests: `flutter test -j 2` (~940 tests, ~7 min).
- Firebase project `project-8e4ae5be-6ac1-49ce-bc8` (PuzzleGame). Google Ads / Firebase / Play Console all on aiforsmart@gmail.com.
- Never commit keystore, `key.properties`, `google-services.json`.
- Phone builds always `--dart-define=TEST_ADS=true`; install as separate test package (`--android-project-arg=rtest=true` → "Master G Test"), never uninstall the Play version. Phone adb over Wi-Fi `192.168.1.2:5555`, install with `adb install -r --no-streaming`.
- Strings: `lib/core/i18n/strings/*.dart` (en, hi, hinglish, te, ta, pa, bho, mr, sa) + `strings/euro.dart` (de, fr, es, it). No Urdu/Arabic (user decision).

## How releases work now (3.x = one app)
- `lib/core/release_stage.dart`: `ReleaseStage.load()` reads Firestore `config/app` at startup (3 s max, cached):
  `stage` 1/2/3, `v2From`/`v3From` dates (India time), `games` map `{id: on|soon|off}`, plus `ads` = unity|admob|off.
- Stage decides coming-soon games, new games first, default theme (1 Neon, 2 Christmas, 3 New Year; January in stage 3: Kites 6–17 Jan, Tiranga 18–31 Jan), sound set (`assets/audio/sfx_v1|v2|v3`), new layouts (stage 3).
- Ads: interstitial after every game (30 s gap, 30 s grace, none in Mom Memory); Undo: first undo per game free, then 1 rewarded ad per step (max 3 in a row). AdMob + Unity both in app, switch by `config/app.ads` (AdMob account suspended until 22 Nov 2026 – user switches when ready).
- Build AAB: `cd puzzle_hub && flutter build appbundle --release --dart-define=STAGE=1 --build-name=X --build-number=N` (current pubspec 3.1.1+27 – bump for next upload).
- Docs: `docs/RELEASE_3.0.0.md` (Firestore fields, build/deploy, What's new), `firestore_rules.txt` (combined rules, publish in console), `website/HOW_TO_DEPLOY.md`, `docs/PENDING_TASKS.md`.

## Done in the last session (this request: "naya game, layout, theme, 300 levels")
1. **300 levels** (committed `d461875`): Ball Sort, Bus Jam, Flow, Hexa Sort, Maze Escape, Screw Jam, Sliding Puzzle, Tile Match. Levels 1–100 unchanged; 101–300 new seeds at top difficulty (`k…RampLevels = 100`). Tests updated (Screw Jam independent-solver check only for 1–100).
2. **Themes** (committed `786811d`): `kites` (Makar Sankranti) and `tiranga` (Republic Day) – painters in `lib/core/ui/festive/season_backgrounds.dart`, frames/greetings in `lib/home/theme_styles.dart`, strings in 13 languages, stage 3, seasonal default in January.
3. **Galaxy Orbit layout – written, NOT committed / not fully tested**: `lib/home/galaxy_layout.dart` (new), wired in `app_layout.dart` (`AppLayout.galaxy`), `games_tab.dart`, `settings_sheet.dart` (preview style 6, added `dart:math` import), `app_theme.dart` (kites theme → galaxy layout), strings `home.layout.galaxy`. Analyzer clean, preview renders fine. Next step: run `flutter test -j 2 test/home`, fix any failures, commit.

## Still to do from this request
4 new games (user chose all four), one by one, each with 4 tiers / how-to text / strings in 13 languages / registry entry / tests:
- **4 in a Row** (vs computer, pass & play; online later)
- **Solitaire** (Klondike)
- **Nonogram** (picture logic, levels)
- **Water Connect** (rotate pipes, levels)
Then: full test run (also `--dart-define=STAGE=1` / `2` for `test/home`), bump version, build AAB + phone test APK.

## User's own pending tasks (from earlier)
Publish `firestore_rules.txt`; Data safety (AdMob + Unity, 10 data types); Firestore `config/app` values; upload AAB; New Year sale prices (₹19/₹199/₹299, 20 Dec–5 Jan); AdMob switch after 22 Nov; Google Ads campaign check; optional Google Ads ⇄ Firebase link (Google Ads → Tools → Data manager → Review & connect → property 558146432).
