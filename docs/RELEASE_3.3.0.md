# Master G 3.3.0 (build 30)

## What is new
- **Raja Mantri Chor Sipahi** (first game on Home): 3 computer levels, or 2–4 friends on one phone.
- **Business**: Club jackpot, market news every 4 rounds, deals between players, pay ₹500 to leave jail, 10 more cards. Only in games on one phone; online games keep the classic rules so that older app versions stay in step.
- **Brain Age**: Daily Check (5 tests, new mix every day) and 3 new tests (12 in all).
- **Block Puzzle**: help that follows the player, wild card.
- **Weekly scorecard**: Leaderboard → This week (and on the Profile page). Points: game 2, win 10, star 3, each day played 20. Replaying a finished level gives only the 2. A new week starts every Monday 00:00 India time; last week's winner is shown. **Publish the new Firestore rules first** (`firestore_rules.txt`), otherwise nobody appears on the weekly board (the player's own card works without them).
- **New default home ("Mountain")**: the first screen is a snowy peak with Raja Mantri on the summit, birds flying below it, the game played last (or the game of the day) and this week's points. All 27 games follow along a trail down the mountain: rock, forest, meadow, lake – one part per category. Every player is moved to it once; Settings still has the other layouts. A season now changes colours and decoration only. Themes that come with their own home (New Year, Galaxy …) still bring it when the player picks them by hand.
- **Travel home** (Settings → Layout, second in the list): a plane with Raja Mantri's boarding pass; the other games ride in train coaches, trucks, on motorbikes and in boats while the scenery passes.
- **New app icon**, theme dates from Firestore.

## Theme from Firestore (`config` → `app`)
New Year is the theme without any of these fields, until 5 January. All fields are **string**.

| Field | Example | What it does |
|---|---|---|
| `kitesFrom` | `2027-01-10` | Makar Sankranti theme from this date. Today's date = at once |
| `tirangaFrom` | `2027-01-22` | Republic Day theme from this date |
| `theme` | `kites` | This theme right now, dates ignored (`newyear`, `kites`, `tiranga`, …). Delete it to return to the dates |

- Without `kitesFrom` / `tirangaFrom`: Makar Sankranti from 6 January, Republic Day from 18 January, both over on 1 February.
- Date always as `YYYY-MM-DD`. Wrong text is ignored.
- Needs stage 3. Players see it the next time they open the app.
- Players who chose a theme themselves keep it.
- "Master G Test" follows these theme fields too (but not `stage` / `games`).

Other fields (`ads`, `stage`, `v2From`, `v3From`, `games`): see `RELEASE_3.0.0.md`.
To hide a game: `games` (map) → `raja_mantri: "off"`.

## Build
```
cd D:\gita\Games\puzzle_hub
D:\flutter\bin\flutter.bat build appbundle --release --dart-define=STAGE=3 --build-name=3.3.0 --build-number=30
```
`STAGE=3` is the look for a first start without internet or without `stage` in Firestore.
A `stage` field in Firestore still decides when it is there.

## Icon and video
```
python tools/icon/make_icon.py                      (then in puzzle_hub: dart run flutter_launcher_icons)
python tools/promo/make_promo.py plan
flutter test test/tool/promo_frames_test.dart --dart-define=PROMO=D:/gita/Games/puzzle_hub/build/promo      (in puzzle_hub)
python tools/promo/make_promo.py video
```
Own voice: save recordings as `puzzle_hub/build/promo/vo_raja.mp3`, `vo_biz.mp3` … (texts in `make_promo.py`), then run `plan`, the Flutter line and `video` again.
