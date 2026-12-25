import 'dart:async';
import 'core/level/level_ui.dart';
import 'core/app_errors.dart';
import 'core/store/update_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/account/auth_screens.dart';
import 'core/ads/ads_service.dart';
import 'core/audio.dart';
import 'core/cloud/cloud_service.dart';
import 'core/release_stage.dart';
import 'core/daily/reminder_service.dart';
import 'core/i18n/i18n.dart';
import 'core/rewards.dart';
import 'core/storage.dart';
import 'core/theme.dart';
import 'core/ui/app_theme.dart';
import 'home/home_screen.dart';
import 'core/cheer.dart';
import 'core/ads/coupon_service.dart';
import 'core/ads/adfree_grant.dart';
import 'core/store/app_store.dart';
import 'core/ads/offline_guard.dart';
import 'core/shortcuts/game_shortcuts.dart';
import 'games/chess/online/online_lobby_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppErrors.install();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Storage.init();
  await I18n.init();
  Cheer.init();
  // Firebase first, so the Firestore release switch (config/app: stage,
  // dates, per-game on/soon/off) is known before the theme and games load.
  try {
    await CloudService.init();
  } catch (e) {
    debugPrint('cloud init failed: $e');
  }
  await ReleaseStage.load();
  await AppThemeController.init();
  await AppAudio.init();
  // Optional services: a failure here must never block the app from starting.
  // Coupons and ad-free grants use their saved state at once and check
  // Firestore in the background (no waiting for the network at start).
  for (final init in [CouponService.refresh, AdFreeGrant.refresh]) {
    unawaited(init().catchError((Object e) => debugPrint('service refresh failed: $e')));
  }
  for (final init in [AdsService.init, ReminderService.init]) {
    try {
      await init();
    } catch (e) {
      debugPrint('service init failed: $e');
    }
  }
  AppAudio.startMusic();
  unawaited(GameShortcuts.init()); // widget taps / icon shortcuts
  installChallengePopup(); // online chess requests from other players
  installLevelUpToast(); // "Level 12!" after a game
  runApp(const PuzzleHubApp());
  // After the first frame: Play shows its own dialog if an update exists.
  unawaited(Future<void>.delayed(const Duration(seconds: 3), AppStore.checkForUpdate));
}

class PuzzleHubApp extends StatelessWidget {
  const PuzzleHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppThemeController.current, I18n.lang]),
      builder: (_, _) => MaterialApp(
        // Rebuild the whole app (back to home) when the language changes so every
        // screen picks up the new strings.
        key: ValueKey(I18n.lang.value),
        locale: I18n.lang.value.materialLocale,
        supportedLocales: const [
          Locale('en'),
          Locale('hi'),
          Locale('te'),
          Locale('ta'),
          Locale('pa'),
          Locale('mr'),
          Locale('de'),
          Locale('fr'),
          Locale('es'),
          Locale('it'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        title: 'Master G',
        debugShowCheckedModeBanner: false,
        navigatorKey: Rewards.navKey,
        theme: buildTheme(Brightness.dark),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeMode.dark,
        home: const AuthGate(home: HomeScreen()),
        builder: (_, child) => UpdateGate(child: OfflineGate(child: child ?? const SizedBox())),
      ),
    );
  }
}
