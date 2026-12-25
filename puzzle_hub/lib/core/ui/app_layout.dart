import 'package:flutter/foundation.dart';

import '../i18n/i18n.dart';
import '../storage.dart';

/// Home screen layouts the player can pick in Settings.
enum AppLayout {
  /// Big cards for new games, then a shelf per category.
  arcade,

  /// The original dark premium glass layout.
  classic,

  /// Indian-festival look: toran header, saree-border cards, thali banner.
  festive,

  /// Festive look with every game on rings around a lit diya.
  chakra,

  /// Category tabs + every game on one screen in big / small tiles (goes
  /// with the new themes; 2.7.0+).
  bento,

  /// One big swipeable game card with a Play button (2.7.0+).
  spotlight,

  /// Personal list: each game with your progress, most played first (2.7.0+).
  journey,

  /// Two columns of cards in mixed heights, like a magazine (2.7.0+).
  mosaic,

  /// Search box + every game A to Z with a quick Play button (2.7.0+).
  az,

  /// One big tile per category that opens in place (2.7.0+).
  rooms,

  /// Game of the day as the sun, other games orbiting as planets (stage 3).
  galaxy,

  /// A snowy peak with birds, then every game along a trail down the
  /// mountain (default since 3.3.0).
  mountain,

  /// Games riding in a plane, a train, trucks, motorbikes and boats.
  travel;

  /// Layouts added in 2.7.0 ("Coming soon" in earlier releases).
  bool get isNew => index >= AppLayout.bento.index && index < AppLayout.mountain.index;

  /// Order in Settings: the default first.
  static List<AppLayout> get picker => [mountain, travel, for (final l in values) if (l.index < mountain.index) l];
  /// Every layout is free for everybody (3.4.0), whatever the stage.
  bool get available => true;

  /// Localised label (keys `home.layout.<name>`).
  String get label => tr('home.layout.$name');
}

/// Global (not per-user) home layout choice, stored under `set.layout`.
/// [current] is a [ValueNotifier] so the games tab and settings rebuild on change.
class AppLayoutController {
  AppLayoutController._();

  static const kLayout = 'set.layout';

  static final ValueNotifier<AppLayout> current = ValueNotifier<AppLayout>(
    AppLayout.mountain,
  );

  /// Set once the Mountain home has been made the default (3.3.0).
  static const _kMountainMigrated = 'set.layout.mountain';

  static AppLayout get layout => current.value;
  static bool get festive => current.value == AppLayout.festive || current.value == AppLayout.chakra;

  /// Loads the saved layout (called from [AppThemeController.init]).
  static Future<void> init() async {
    // Everybody moves to the Mountain home once; Settings can switch back.
    if (!Storage.globalBool(_kMountainMigrated)) {
      await Storage.setGlobalBool(_kMountainMigrated, true);
      await Storage.setGlobalString(kLayout, AppLayout.mountain.name);
    }
    final s = Storage.globalString(kLayout);
    final l = AppLayout.values.firstWhere(
      (l) => l.name == s,
      orElse: () => AppLayout.mountain,
    );
    current.value = l.available ? l : AppLayout.mountain;
  }

  static Future<void> select(AppLayout l) async {
    if (!l.available) l = AppLayout.mountain;
    current.value = l;
    await Storage.setGlobalString(kLayout, l.name);
  }
}
