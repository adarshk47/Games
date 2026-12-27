# Master G website – how to update and deploy

Site: **games.mitrojan.in** (Firebase Hosting site `masterg-games`, project PuzzleGame).
There is one web game at `/play/`. Which games, theme and look players see comes from
Firestore `config/app`, the same as in the app (see `docs/RELEASE_3.0.0.md`).

| Path | What it is |
|---|---|
| `public/index.html` | Home page (Play / Download buttons) |
| `public/play/` | The web game: a copy of `puzzle_hub/build/web`, not in git |

The old `play/v1`, `v2`, `v3` folders and `schedule.js` are no longer used; `firebase.json`
leaves the old folders out of the upload.

## 1. Build the web game
Use PowerShell. Git Bash changes `/play/` into a Windows path and the build stops.
```
cd D:\gita\Games\puzzle_hub
D:\flutter\bin\flutter.bat build web --release --base-href /play/ --dart-define=STAGE=3 --no-wasm-dry-run
```
Copy everything from `puzzle_hub\build\web` into `website\public\play`.

## 2. Deploy
```
cd D:\gita\Games\website
firebase deploy --only hosting:masterg-games
```
If it asks to log in: `firebase login` with **aiforsmart@gmail.com**, then deploy again.

## 3. Undo a deploy
Firebase Console → **Hosting** → site `masterg-games` → **Release history** →
on an older release, **⋮ → Rollback**.
