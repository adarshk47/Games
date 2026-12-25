# Master G – next update wishlist (noted 2026-10-11, decisions updated 2026-10-13)
Do NOT start until the user says so.

1. **In-app update** – the app itself asks to update when a newer Play version exists
   (Play In-App Updates API).
2. **Rate us 5★** – shown on a WIN, **randomly, not every time** (Play In-App Review API).
3. **Home-screen widget / shortcuts** – 1 row × 3 columns of games; tap opens that game
   directly (deep link). App-icon long-press shortcuts use the same links.
4. **Offline play limit**
   - >5 minutes of play without internet → popup asking to turn internet on (again if they
     switch it off right after).
   - Ways to get 5 more offline minutes: **watch 2 ads** (while online) **or pay 100 coins**.
   - When internet comes back after the free period → interstitial first.
   - Ad-free users (pass / approved grant / coupon) are exempt and play offline freely.
5. **Ads placement (decided)**
   - Interstitial after **every game end, win or lose** (already so; keep).
   - **Banner ad at the bottom** of screens (where it doesn't cover gameplay; confirm screens).
   - **Deleting your own records** (reset progress / records) requires watching an ad.
   - No ads for ad-free users.
6. **Rewarded coin ads: no limits** – remove the 15/day cap **and** the 5-minute cooldown.
7. **Undo in every game, ad per step** – back 1 step = 1 ad, 2 steps = 2 ads, **max 3 steps = 3 ads**.
   Also ads for hint and extra life / continue; add an ad option wherever coins are offered.
8. **2048 undo** (part of 7).
9. **BUG – Sudoku: numbers cannot be entered** (reproduce on phone, fix first).
10. **Coupons – admin**
    - Coupons live only in Firestore `coupons/{CODE}` (user created none yet).
    - Assign a coupon to a specific user (uid/email); others get "not valid for this account".
    - Log redemptions (`coupons/{CODE}/redemptions/{uid}`: name, email, date, version) to see who uses it.
    - Revoke: `active: false` or delete the user's redemption → ads return on next start / Shop open.
    - Step-by-step Firebase guide for create / assign / see users / revoke.
11. **How to play** – ❓ button in every game's top bar, step-by-step rules in 9 languages;
    interstitial when they close it and go back (not for ad-free users).
12. **Coins in every game, kept low** – every game (including puzzle/level games) pays a small
    amount of coins; review all reward amounts and keep them low.
13. **Ranking serial numbers** – show the rank number (1, 2, 3 …) on every leaderboard row.
14. **Feedback & Rate in Profile** – Profile tab gets "Rate us" (Play review / store page) and
    "Send feedback" (email to aiforsmart@gmail.com) so anyone can give it any time.

**Started 2026-10-13.**

## Status 2026-10-13 (v1.0.10+14 installed on phone, all 797 tests pass)
Done: 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14.

### Still to do (user will check the app and add improvements first – wait for go)
- **Point 3: home-screen widget 1×3** – not started.
- **Chakra: go back to the earlier version** – user prefers the first chakra (about 12 games
  on the wheel, the rest as cards below it). Revert commit "Chakra fits every game…"
  (game_chakra.dart itemSize/radii/hub changes + test/home/chakra_fit_test.dart).
- Long game titles wrap to two lines in the top bar since the ❓ button was added
  (e.g. "Block Puzzle · Extreme") – shrink/ellipsize the title.
- Undo is not in Block Puzzle, Hexa Sort, Screw Jam, Bus Jam (ask if wanted).
- Build the AAB for 1.0.10 after the next round; user must re-publish firestore.rules
  (coupon redemptions rule).
15. **Rate each game** – players can rate individual games (stars) inside the app.
16. **Which game is played most** – the developer must be able to see play counts per game
    (and the per-game ratings), e.g. Firestore `game_stats/{gameId}` counters or Firebase Analytics.

## Round 2026-10-17 (in progress)
17. **Save & continue every game** – leaving mid-game must resume where you left (only 2048 and
    Sudoku did). Block Puzzle done.
18. **Hint in every game** – "what is the next good move" (missing in Block Puzzle, Ball Sort,
    Sliding Puzzle, Focus Colors, Hexa, Chess, Memory...).
19. **New, nicer logo / app icon.**
20. **Arrow Maze shapes** – boards shaped like a train, bus, plane, mountain, city skyline (city
    in the background) or letters/quotes; arrows slide out of that shape.
21. Production access answers given in chat (closed test ends 2026-10-18).
22. **Online 2-player games (Chess first, then any 2-player game)** – signed-in players only:
    - "Online / available" switch: players can show themselves as ready to play.
    - **Quick match**: play a random available player.
    - **Unique player name**: search a player by name and send a game request; they accept/decline.
    - Live game; moves sync through Firestore (rules so each player only moves in their own game).
23. **Edge-to-edge (Play warning on 1.0.11)** – "Edge-to-edge may not display for all users" (Android 15 /
    SDK 35). Fix later: in `android/app/.../MainActivity.kt` override `onCreate` and call
    `enableEdgeToEdge()` before `super.onCreate` (add `androidx.activity:activity-ktx` to
    `android/app/build.gradle.kts`), then check every screen on the phone that nothing hides under the
    status / navigation bar (SafeArea). User said: not now, do it in a later update.

## Status 2026-10-19 – v2.0.0 (build 17), first production release
Production access approved. Shipped since 1.0.10:
- 1.0.11: save & continue in 14 games; hints (one ad each) in every game.
- 1.0.12: Arrow Maze picture boards (pictures, mini pictures on small boards, big letters every
  3rd level); Bus Jam chibi passengers; ivory / ebony chess pieces; sign-out wipes the phone's
  copy (cloud keeps it) and a different account never inherits the old data.
- 2.0.0:
  - **Online Chess (item 22, first part done):** unique player name (`handles/`), "Available"
    switch + lastSeen heartbeat, Quick match queue, search by name + challenge, incoming
    challenge pop-up anywhere in the app, live game synced through Firestore (`games/`),
    resign, claim win when the opponent is silent 5 min, wins / losses on the profile.
    Entry: Chess menu → "Play online". Code: `lib/core/cloud/online_service.dart`,
    `lib/games/chess/online/`.
  - **Ads:** interstitial after every 2 games, or at the next game end once 1 minute has passed
    since the last one (never in the middle of a game – AdMob policy). One rewarded ad = 3 undo
    steps.
- **User must publish the new `firestore.rules`** (players, handles, challenges, queue, games),
  otherwise online play gets "permission denied". Copy: `D:\gita\Games\firestore_rules.txt`.

Still open:
- 23 edge-to-edge (Android 15) – later, user said not now.
- 22 rest: other 2-player games online (Hexa / 2048 races etc., see list in chat), draw offers,
  online clocks, friends list.
- New app icon (Gemini sign-in needed).

## Status 2026-10-23 – v2.1.0 (build 18) AAB built
Since 2.0.0: Ludo (cpu / pass & play / online rooms, quick match, challenges), Saanp-Seedhi
(same three modes; online uses the ludo_games docs with game = 'snakes'), Brain Age (15+, small
age bands, range result, tips, practice), Mom Memory enabled (last), new default "Arcade" home
(hero cards, game of the day, Top games from game_stats plays, category shelves; chakra still in
Settings), pure white / black chess pieces, Arrow Maze ~2x arrows + black-on-white / white-on-black
styles, Bus Jam bus-stop + park look, ad-free grant / coupon re-checked when the user signs in.
**Publish firestore_rules.txt before releasing** (ludo_* rules, queue 'game' field).

## Noted 2026-10-24 (do later, when the user says)
- **AdMob suspended** (invalid clicks/impressions) Oct 23 – Nov 22, 2026. No ads / payments on hold.
- **Remove "watch ad for coins" completely** (user's decision): Shop `_adCard` / `_watchAd` in
  lib/core/shop/shop_screen.dart, `AdsService.watchAdForCoins`, `rewardedCoins`, `rewardedToday`,
  strings shop.watch_ad_title / shop.ads_unlimited / shop.watch, tests in test/economy/economy_test.dart.
  Keep undo / hint / extra-chance ads and interstitials.
- Phone builds: always `--dart-define=TEST_ADS=true` (added 2026-10-24). The user's own phone is
  already a registered AdMob test device.
- Do NOT build any APK until the user asks. The 2.1.0+18 AAB was built before this note; rebuild it
  after the coin-ad removal.
- **Next build: turn AdMob off temporarily** (user, 2026-10-24). Planned: ad provider switch
  (AdMob / Unity / Off, read from Firestore so it can change without an update), Unity Ads as
  default (user creates Unity account: Game ID + Rewarded/Interstitial/Banner units), test mode on
  own/tester phones, app-ads.txt Unity line, Data safety update. Then In-App Purchase (Play
  Billing): ad-free 1 month ₹49 sub / 1 year ₹399 sub / lifetime ₹499, coins 500 ₹29 / 1500 ₹79 /
  5000 ₹199 (prices to confirm), restore via cloud account. User must create the Play payments
  profile first. Waiting for the user's go and answers (prices, coin packs, banner).
- 2026-10-24 (noted only, wait for the user's go):
  - **Remove AdMob ads completely for now.** Easiest: `kAdsEnabled` default false in
    lib/core/features.dart (featuresOn also gates offline_guard, continue_offer, level_gate, shop
    ad card and profile record-delete ad – check each still works with ads off: hints/undo become
    free because no ad is available).
  - **Unity Ads Game ID (Android): 800409679.** Ad units still to be created by the user in the
    Unity dashboard (Monetization → Ad Units; default Rewarded_Android / Interstitial_Android /
    Banner_Android). Unity audience question answered "No" (not for children, 13+).
  - **Unity placements ready (2026-10-24):** BP_Rewarded_Android (Rewarded),
    BP_Interstitial_Android (Interstitial), BP_Banner_Android (Banner), all in game 800409679
    "Master G: Brain Puzzle Games". Still needed from the user before release: Unity payment info
    (any time), and a decision on test mode for own/tester phones (Unity dashboard → Testing →
    test devices, or our TEST_ADS flag).
- 2026-10-24 DONE (code only, no build yet): AdMob removed (package, manifest app id, code);
  Unity Ads (game 800409679, BP_* placements, test mode in debug / TEST_ADS builds); remote switch
  Firestore config/app.ads = 'unity' | 'off'; interstitial every 2 games; coin ads 10/day, 2 min gap;
  In-app purchase (in_app_purchase): adfree_1m (₹9, consumable), adfree_1y (₹39, consumable),
  adfree_lifetime (₹99, non-consumable), Diwali sale strike prices ₹49/₹399/₹499 until 17 Nov 2026
  (then raise Play prices). Needs: version bump 2.2.0+19, AAB, internal-testing upload, products in
  Play Console, Data safety update (Unity Ads + purchases), app-ads.txt Unity line, publish rules.
- 2026-10-24: 2.2.0 (19) AAB on internal testing, purchases + restore tested OK by the user.
  **Held for the next update (user's call):** Firestore purchase log `purchases/{orderId}` (code
  committed after the 2.2.0 build, AppInfo.version 2.2.0) – ship with the next feature update
  (bump to 2.2.1+20 or higher). User still has to publish firestore_rules.txt (purchases, config,
  ludo_*) and create Firestore config/app {ads: 'unity'}. Privacy policy updated + live (Unity,
  purchases, online play). Play Console App content: Data safety (purchase history, device IDs),
  content rating (digital purchases = Yes), Ad ID declaration. After 17 Nov: raise prices to
  ₹49 / ₹399 / ₹499. Waiting for the user's next feature ideas.
- Next update (with the purchase log): **refund → ads back.** Option 1 (chosen as default): developer
  creates Firestore `iap_revoked/{uid}` after refunding (uid from purchases log); app checks at start
  and clears iap.adfree.until / iap.adfree.lifetime. Option 2 later: Cloud Function + Play Voided
  Purchases API (Blaze plan). Today a refunded 1m/1y keeps running till it ends; lifetime stays on
  the phone that has it (Revoke stops restore elsewhere).
- 2026-10-24 built (code only, NO build/AAB until the user says): chess vector pieces (creamy
  white + light red / pure black); compact ad-free request (send only); refund revoke via
  iap_revoked/{uid}; leaderboards for every game (+ rules maxScores), top-10 podium; score share
  card + WhatsApp invites (room code / player name); Brain Age share + 2 new tests (Number Order,
  Grid Memory); back → Home, double back exits; Minesweeper think time; Ludo / Saanp-Seedhi home
  dice + riddle dice; purchase log. Publish firestore_rules.txt again (boards, iap_revoked).
- 2026-10-24 NOTED ONLY (do when the user says): **AdMob ⇄ Unity switch.** Firestore
  `config/app.ads` = 'unity' | 'admob' | 'off'. Re-add google_mobile_ads + manifest
  APPLICATION_ID (ca-app-pub-4083049312549641~9106028856) + UMP consent; restore the AdMob
  rewarded / interstitial / banner code from git (before commit 2267f42) behind a provider
  interface next to Unity (lib/core/ads/ads_service.dart, banner_strip.dart). TEST_ADS / debug →
  test units for both. AdMob account suspended until 22 Nov 2026 – switch to 'admob' only after.
  app-ads.txt already has both.
- 2026-10-24 new requests (noted):
  1. **Forced update:** if a newer Play version exists, block play until updated (in_app_update
     IMMEDIATE flow; app already uses in_app_update for a flexible prompt – make it mandatory).
  2. **Mom Memory:** remove Baby Items Match, Hospital Bag, What's Missing, Match the Pairs (word
     pairs), Where Was It; keep the rest (lullaby, breathe, story recall) and add a new calm memory
     game.
  3. **Leaderboard for players not signed in:** show their local (offline) score at the END of the
     list (even if it would rank higher) with "Sign in to join the leaderboard".
  4. (message cut off – ask the user)
- 2026-10-27 noted for the next update (do NOT build yet – wait for the user's go):
  1. **New app languages:** European languages (German, French, Spanish, Italian – confirm the
     list with the user), **Urdu** and **Arabic** (Saudi Arabia). Urdu and Arabic are
     right-to-left: needs RTL layout checks (Directionality, mirrored icons/arrows, board games
     stay left-to-right), Arabic/Urdu fonts, and the string modules in lib/core/i18n/strings/*.dart
     (AppLang enum + languagesFor() country order: SA/AE → Arabic first, PK → Urdu first).
     Also add the matching Play Store listing translations.
  2. Europe/UK launch (when these languages land): GDPR consent popup for Unity ads, EU DSA
     trader status in Play Console, privacy policy update.
- 2026-10-27 more notes for the next development round (do NOT build yet):
  3. **Leaderboard shows country next to the name:** every row (podium, Top 10, others) shows
     the player's flag (and country code) beside the name. Entries already store `country`
     (leaderboard_service.dart LeaderEntry.country); use countries.dart for the flag emoji.
  4. **Play Console warning "Improve your app's memory and performance with R8 optimization –
     your R8 configuration could be causing higher memory usage and lower performance":**
     android/app/proguard-rules.pro has very broad keep rules (`-keep class androidx.work.** { *; }`,
     `-keep class androidx.room.** { *; }`, `-keep class com.dexterous.** { *; }`) that stop R8
     from shrinking/optimising those libraries. Replace them with the narrow rules the libraries
     ship themselves (consumer rules), check gradle.properties has no R8 full-mode opt-out,
     then build, install with TEST_ADS and test notifications/reminders (flutter_local_notifications)
     + WorkManager + every game before releasing.
- 2026-10-29 (user, noted – do when building the next AABs): **remove mitrojan.in and AYUSH
  from the app everywhere** – Profile "More from Mitrojan" tile (AppInfo.brandUrl), the
  "Our websites" section entries for Mitrojan + AYUSH (AppInfo.websites), and any other
  mention. Gita / Ramcharitmanas links stay planned (URLs still pending). More feedback on
  V1/V2/V3 to come from the user.
- 2026-10-29 UPDATE (user): **keep the mitrojan.in link** (Profile tile + "Our websites"); remove only
  AYUSH (ayush.mitrojan.in) from the app.
- 2026-10-29 DONE in V3 test build: German/French/Spanish/Italian (lib/core/i18n/strings/euro.dart),
  new soft sound effects, Profile order (Google login, name/country, leaderboard, Settings card),
  AYUSH link and shop coin-ad removed. User decision: NO Urdu/Arabic, do not promote in those regions.
- 2026-12-20 (user) **3.4.0 (build 31), next update after 3.3.0**: Raja Mantri online multiplayer
  (quick match, room code, challenge; same ludo_games rules, no Firestore change) + "Play nearby, no internet"
  for Raja Mantri, Ludo, Snakes, Business and Chess (hotspot / same Wi-Fi, 4-digit room code, TCP port 47832,
  lib/core/cloud/nearby_service.dart). Online over internet stays too. Code is done; still to try on two real
  phones. User will give more improvements for 3.4.0 later: do not build its AAB before that.
- 2026-12-25 3.4.0 "top level" part 1: music loops as OGG (6.8 MB -> 0.9 MB; tools/audio/make_music.py converts
  with ffmpeg), no network waits at start (config/app, coupons and ad-free grants use the saved state and refresh in
  the background; a config/app change now shows from the NEXT start), crash safety (lib/core/app_errors.dart: errors
  caught, friendly note instead of a grey box, last 5 errors kept on the phone and added to "Send feedback" mails
  only), release builds keep Dart debug symbols outside the app (--split-debug-info=../symbols/<version>, script
  puzzle_hub/build/w/lane_build34.sh). Keep the symbols folder of every released version.

## Player Level (part 2, done)

- Level 1–100 for all games together. XP: 10 per finished game, +15 for a
  win, +5 per star of a new level, +20 for the first game of the day.
- 12 titles (Naya Khiladi → Master G), each with its own frame colour.
- Each new level pays 20 + 2×level coins (coin history: "achievement").
- XP never goes below what the old records are worth, so old players and
  players restored from the cloud keep their level (no coins for those).
- Profile: level card. Home: level chip next to the welcome line. Tap
  either for the Level screen.
- Every home layout is now free in every stage.
