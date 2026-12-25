import 'dart:async';
import 'spotlight_journey_layouts.dart';
import 'bento_layout.dart';
import 'mountain_layout.dart';
import 'travel_layout.dart';
import 'more_layouts.dart';
import 'galaxy_layout.dart';
import 'theme_styles.dart';
import '../core/cloud/analytics.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/level/level_ui.dart';
import '../core/account/account_service.dart';
import '../core/daily/daily_hub_screen.dart';
import '../core/game_info.dart';
import '../core/i18n/i18n.dart';
import '../core/rewards.dart';
import '../core/ui/app_logo.dart';
import '../core/ui/app_layout.dart';
import '../core/ui/app_theme.dart';
import '../core/ui/festive/festive_painters.dart';
import '../core/ui/festive/festive_palette.dart';
import '../core/ui/ui.dart';
import '../core/ui/how_to_play.dart';
import '../games/registry.dart';
import 'game_chakra.dart';
import '../core/shortcuts/game_shortcuts.dart';
import '../core/cloud/game_stats.dart';

/// "Game of the day" pick: rotates through [list] by calendar date.
GameInfo gameOfTheDay(List<GameInfo> all, [DateTime? now]) {
  // "Coming soon" games are never the game of the day.
  final playable = [for (final g in all) if (!g.comingSoon) g];
  final list = playable.isEmpty ? all : playable;
  final d = now ?? DateTime.now();
  final day = DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(2024)).inDays;
  return list[day % list.length];
}

/// Opens [g] with the hub's fade + slide transition.
Future<void> openGame(BuildContext context, GameInfo g) {
  if (g.comingSoon) {
    return showPremiumDialog(
      context,
      emoji: g.emoji ?? '🔒',
      title: '${g.title} · ${tr('home.coming_soon')}',
      message: tr('home.coming_soon_text', {'game': g.title}),
      dismissible: true,
      actions: [DialogAction(tr('common.ok'), () {}, primary: true)],
    );
  }
  unawaited(GameShortcuts.played(g.id, games)); // widget / icon shortcuts
  GameStats.played(g.id); // developer: which game is played most
  Analytics.gameOpened(g.id); // ad campaigns: installs that really play
  return _openGame(context, g);
}

Future<void> _openGame(BuildContext context, GameInfo g) => HowToPlay.run(
  g,
  () => Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (ctx, _, _) => g.builder(ctx),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    ),
  ),
);

/// Home "Games" tab: header, featured / game-of-the-day banner, game grid.
class GamesTab extends StatefulWidget {
  const GamesTab({super.key, this.bottomInset = 0, this.onOpenShop});

  /// Extra bottom padding so the last row clears the floating nav bar.
  final double bottomInset;
  final VoidCallback? onOpenShop;

  @override
  State<GamesTab> createState() => _GamesTabState();
}

class _GamesTabState extends State<GamesTab> {
  /// Entrance animations only run for widgets built in the first frame, so
  /// cards scrolling into view later do not replay them.
  bool _intro = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _intro = false);
    unawaited(GameStats.refreshTop());
  }

  Future<void> _open(GameInfo g) async {
    await openGame(context, g);
    if (mounted) setState(() {}); // refresh level / best stats
  }

  Widget _enter(Widget w, int delayMs, {double dy = 0.15}) => _intro
      ? w
            .animate(delay: delayMs.ms)
            .fadeIn(duration: 450.ms)
            .slideY(begin: dy, end: 0, curve: Curves.easeOutCubic)
      : w;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLayout>(
      valueListenable: AppLayoutController.current,
      builder: (context, layout, _) => switch (layout) {
        AppLayout.mountain => _buildMountain(context),
        AppLayout.travel => TravelHome(
            header: _Header(onOpenShop: widget.onOpenShop),
            games: games,
            gameOfDay: gameOfTheDay(games),
            categories: _ways,
            onOpen: _open,
            bottomInset: widget.bottomInset,
          ),
        AppLayout.arcade => _buildArcade(context),
        AppLayout.classic => _buildClassic(context),
        AppLayout.festive => _buildFestive(context),
        AppLayout.chakra => _buildChakra(context),
        AppLayout.bento => _buildBento(context),
        AppLayout.spotlight => SpotlightHome(
            header: _Header(onOpenShop: widget.onOpenShop),
            games: [
              for (final g in games) if (g.featured) g,
              for (final g in games) if (!g.featured) g,
            ],
            categories: [for (final (key, emoji, ids) in _shelves) (tr(key), emoji, ids)],
            onOpen: _open,
            bottomInset: widget.bottomInset,
          ),
        AppLayout.journey => JourneyHome(
            header: _Header(onOpenShop: widget.onOpenShop),
            games: games,
            onOpen: _open,
            bottomInset: widget.bottomInset,
          ),
        AppLayout.mosaic => MosaicHome(
            header: _Header(onOpenShop: widget.onOpenShop),
            games: games,
            onOpen: _open,
            bottomInset: widget.bottomInset,
          ),
        AppLayout.az => AzHome(
            header: _Header(onOpenShop: widget.onOpenShop),
            games: games,
            onOpen: _open,
            bottomInset: widget.bottomInset,
          ),
        AppLayout.rooms => RoomsHome(
            header: _Header(onOpenShop: widget.onOpenShop),
            games: games,
            rooms: [for (final (key, emoji, ids) in _shelves) (tr(key), emoji, ids)],
            onOpen: _open,
            bottomInset: widget.bottomInset,
          ),
        AppLayout.galaxy => GalaxyHome(
            header: _Header(onOpenShop: widget.onOpenShop),
            games: games,
            sun: gameOfTheDay(games),
            onOpen: _open,
            bottomInset: widget.bottomInset,
          ),
      },
    );
  }

  Widget _buildClassic(BuildContext context) {
    final featured = games.where((g) => g.featured).toList();
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
    final hPad = width < 360 ? 14.0 : 18.0;

    return CustomScrollView(
      key: const ValueKey('classic_layout'),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 4),
            child: _Header(onOpenShop: widget.onOpenShop),
          ),
        ),
        if (games.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 0),
              child: _enter(
                featured.isNotEmpty
                    ? _FeaturedCarousel(
                        list: [gameOfTheDay(games), ...featured.where((g) => g != gameOfTheDay(games))],
                        firstIsDaily: true,
                        onOpen: _open,
                        banner: _classicBanner,
                      )
                    : _Banner(
                        g: gameOfTheDay(games),
                        label: tr('home.game_of_the_day'),
                        onTap: () => _open(gameOfTheDay(games)),
                      ),
                200,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad + 4, 22, hPad, 10),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    tr('home.all_games'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Pal.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppThemeController.theme.accent.withValues(
                      alpha: 0.3,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${games.length}',
                    style: const TextStyle(
                      color: Pal.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, widget.bottomInset + 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: 204,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _enter(
                _GameCard(
                  key: ValueKey('game_${games[i].id}'),
                  g: games[i],
                  onTap: () => _open(games[i]),
                ),
                300 + i * 70,
                dy: 0.2,
              ),
              childCount: games.length,
            ),
          ),
        ),
      ],
    );
  }

  /// Game shelves of the Arcade layout (any game not listed goes to "More").
  static const _shelves = [
    ('home.shelf.board', '🎲', ['raja_mantri', 'ludo', 'snakes', 'business', 'chess', 'dominoes', 'four_row', 'solitaire']),
    ('home.shelf.brain', '🧠', ['brain_age', 'memory_boost', 'focus_color', 'sudoku', 'game_2048']),
    ('home.shelf.puzzle', '🧩', ['arrow_maze', 'maze_escape', 'block_puzzle', 'flow_pairs', 'sliding_puzzle', 'minesweeper', 'nonogram', 'water_pipes']),
    ('home.shelf.sort', '🎯', ['ball_sort', 'screw_jam', 'bus_jam', 'tile_match', 'hexa_sort']),
    ('home.shelf.calm', '🤰', ['mom_memory']),
  ];

  /// Arcade layout: header, big cards for the new / popular
  /// games, then a horizontal shelf per category.
  /// New games (this release) and the game of the day as big tiles, then
  /// every game; tabs per category.
  Widget _buildBento(BuildContext context) {
    final gotd = gameOfTheDay(games);
    final big = [
      for (final g in games) if (g.featured && !g.comingSoon) g,
      if (!gotd.featured) gotd,
    ].take(4).toList();
    return BentoHome(
      header: _Header(onOpenShop: widget.onOpenShop),
      games: games,
      big: big,
      categories: [for (final (key, emoji, ids) in _shelves) (tr(key), emoji, ids)],
      onOpen: _open,
      bottomInset: widget.bottomInset,
    );
  }

  /// Default home: the peak with the top game, then every game along the
  /// trail down the mountain.
  Widget _buildMountain(BuildContext context) => MountainHome(
        header: _Header(onOpenShop: widget.onOpenShop),
        games: games,
        gameOfDay: gameOfTheDay(games),
        categories: _ways,
        onOpen: _open,
        bottomInset: widget.bottomInset,
      );

  /// The shelves as parts of the Mountain / Travel homes; the single calm
  /// game sits with the brain games.
  List<(String, String, List<String>)> get _ways => [
        for (final (key, emoji, ids) in _shelves)
          if (key != 'home.shelf.calm') (tr(key), emoji, [...ids, if (key == 'home.shelf.brain') 'mom_memory']),
      ];

  Widget _buildArcade(BuildContext context) => ValueListenableBuilder<List<String>>(
        valueListenable: GameStats.top,
        builder: (context, _, _) => _arcade(context),
      );

  Widget _arcade(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < 360 ? 14.0 : 18.0;
    final featured = games.where((g) => g.featured).toList();
    final byId = {for (final g in games) g.id: g};
    final listed = <String>{for (final s in _shelves) ...s.$3};
    final top = [for (final id in GameStats.top.value) ?byId[id]].take(8).toList();
    final shelves = <(String, String, List<GameInfo>)>[
      if (top.length >= 3) (tr('home.shelf.top'), '🔥', top),
      for (final (key, emoji, ids) in _shelves)
        if (ids.any(byId.containsKey)) (tr(key), emoji, [for (final id in ids) ?byId[id]]),
      if (games.any((g) => !listed.contains(g.id))) (tr('home.shelf.more'), '✨', [for (final g in games) if (!listed.contains(g.id)) g]),
    ];
    return CustomScrollView(
      key: const ValueKey('arcade_layout'),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 4),
            child: _Header(onOpenShop: widget.onOpenShop),
          ),
        ),
        if (ThemeStyle.greeting() case final greet?)
          SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 0), child: _enter(greet, 100)),
          ),
        if (featured.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _enter(
                SizedBox(
                  height: 180,
                  child: ListView.separated(
                    key: const ValueKey('arcade_featured'),
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    itemCount: featured.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) => ThemeStyle.frame(
                      _HeroCard(
                        key: ValueKey('game_${featured[i].id}'),
                        g: featured[i],
                        width: math.min(width * 0.78, 340),
                        onTap: () => _open(featured[i]),
                      ),
                      radius: 26,
                    ),
                  ),
                ),
                150,
              ),
            ),
          ),
        if (games.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 18, hPad, 0),
              child: _enter(
                _Banner(
                  g: gameOfTheDay(games),
                  label: tr('home.game_of_the_day'),
                  onTap: () => _open(gameOfTheDay(games)),
                ),
                200,
              ),
            ),
          ),
        for (final (i, (title, emoji, list)) in shelves.indexed) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad + 2, 22, hPad, 10),
              child: Row(children: [
                Text(emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pal.text, fontSize: 17, fontWeight: FontWeight.w900)),
                ),
                Text('${list.length}', style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: _enter(
              SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, j) => ThemeStyle.frame(
                    _ShelfTile(
                      key: featured.contains(list[j]) || (i == 0 && top.length >= 3) ? null : ValueKey('game_${list[j].id}'),
                      g: list[j],
                      rank: i == 0 && top.length >= 3 ? j + 1 : null,
                      onTap: () => _open(list[j]),
                    ),
                  ),
                ),
              ),
              250 + i * 80,
            ),
          ),
        ],
        SliverToBoxAdapter(child: SizedBox(height: widget.bottomInset + 20)),
      ],
    );
  }

  static Widget _classicBanner(GameInfo g, String label, VoidCallback onTap) =>
      _Banner(g: g, label: label, onTap: onTap);

  static Widget _thaliBanner(GameInfo g, String label, VoidCallback onTap) =>
      _ThaliBanner(g: g, label: label, onTap: onTap);

  /// Festive header and banner, then every game on a diya chakra.
  Widget _buildChakra(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < 360 ? 14.0 : 18.0;
    final size = math.min(width - hPad * 2, 460.0);
    final gotd = gameOfTheDay(games);
    final extra = GameChakra.overflowOf(games, size);

    return CustomScrollView(
      key: const ValueKey('chakra_layout'),
      slivers: [
        const SliverToBoxAdapter(
          child: RepaintBoundary(
            child: SizedBox(
              height: 44,
              width: double.infinity,
              child: CustomPaint(painter: ToranPainter()),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 2, hPad, 4),
            child: _Header(onOpenShop: widget.onOpenShop, festive: true),
          ),
        ),
        if (games.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 0),
              child: _enter(
                _ThaliBanner(
                  g: gotd,
                  label: tr('home.game_of_the_day'),
                  onTap: () => _open(gotd),
                ),
                200,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad + 2, 20, hPad, 4),
              child: Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 22,
                    child: CustomPaint(painter: DiyaPainter()),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      tr('home.all_games'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Festive.zariLight,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('home.chakra_hint'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: const TextStyle(color: Pal.textDim, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _enter(
                  GameChakra(
                    list: games,
                    onOpen: _open,
                    gameOfDay: gotd,
                    size: size,
                  ),
                  300,
                  dy: 0.05,
                ),
              ),
            ),
          ),
        ],
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 14, hPad, widget.bottomInset + 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: width >= 600 ? 3 : 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: 216,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _FestiveGameCard(
                key: ValueKey('game_${extra[i].id}'),
                g: extra[i],
                onTap: () => _open(extra[i]),
              ),
              childCount: extra.length,
            ),
          ),
        ),
      ],
    );
  }

  /// Indian-festival layout: toran header, thali banner, saree-border cards.
  Widget _buildFestive(BuildContext context) {
    final featured = games.where((g) => g.featured).toList();
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
    final hPad = width < 360 ? 14.0 : 18.0;
    final t = AppThemeController.theme;

    return CustomScrollView(
      key: const ValueKey('festive_layout'),
      slivers: [
        const SliverToBoxAdapter(
          child: RepaintBoundary(
            child: SizedBox(
              key: ValueKey('festive_toran'),
              height: 44,
              width: double.infinity,
              child: CustomPaint(painter: ToranPainter()),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 2, hPad, 4),
            child: _Header(onOpenShop: widget.onOpenShop, festive: true),
          ),
        ),
        if (games.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 0),
              child: _enter(
                featured.isNotEmpty
                    ? _FeaturedCarousel(
                        list: [gameOfTheDay(games), ...featured.where((g) => g != gameOfTheDay(games))],
                        firstIsDaily: true,
                        onOpen: _open,
                        banner: _thaliBanner,
                      )
                    : _ThaliBanner(
                        g: gameOfTheDay(games),
                        label: tr('home.game_of_the_day'),
                        onTap: () => _open(gameOfTheDay(games)),
                      ),
                200,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad + 2, 22, hPad, 10),
            child: Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 22,
                  child: CustomPaint(painter: DiyaPainter()),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tr('home.all_games'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Festive.zariLight,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Festive.marigoldDeep, Festive.kumkum],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Festive.zari.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Text(
                    '${games.length}',
                    style: const TextStyle(
                      color: Pal.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 1.6,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Festive.zari,
                          t.highlight.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, widget.bottomInset + 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: 216,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _enter(
                _FestiveGameCard(
                  key: ValueKey('game_${games[i].id}'),
                  g: games[i],
                  onTap: () => _open(games[i]),
                ),
                300 + i * 70,
                dy: 0.2,
              ),
              childCount: games.length,
            ),
          ),
        ),
      ],
    );
  }
}

/// Short stat line for a game card and whether the game is still unplayed.
(String, bool) _statOf(GameInfo g) {
  final levels = Rewards.levels(g.id);
  final best = Rewards.best(g.id);
  final plays = Rewards.plays(g.id);
  if (levels > 0) return ('⭐ $levels', false);
  if (best > 0) return ('🏆 $best', false);
  if (plays > 0) return ('▶ $plays', false);
  return (tr('home.new_badge'), true);
}

class _Header extends StatelessWidget {
  const _Header({this.onOpenShop, this.festive = false});
  final VoidCallback? onOpenShop;
  final bool festive;

  @override
  Widget build(BuildContext context) {
    final t = AppThemeController.theme;
    final a = AccountService.I;
    final name = a.name.trim().isEmpty ? tr('home.player') : a.name.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const AppLogo(size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ShaderMask(
                    shaderCallback: (r) =>
                        (festive
                                ? const LinearGradient(
                                    colors: [
                                      Festive.zariLight,
                                      Festive.marigold,
                                      Festive.zari,
                                    ],
                                  )
                                : t.wordmark)
                            .createShader(r),
                    child: const Text(
                      'Master G',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CoinPill(onTap: onOpenShop),
            const SizedBox(width: 8),
            GlassCard(
              key: const ValueKey('home_daily'),
              blur: 0,
              radius: 18,
              padding: const EdgeInsets.all(9),
              onTap: () => DailyPage.open(context),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: Pal.text,
                size: 22,
              ),
            ),
            const SizedBox(width: 8),
            GlassCard(
              key: const ValueKey('home_settings'),
              blur: 0,
              radius: 18,
              padding: const EdgeInsets.all(9),
              onTap: () => showSettingsSheet(context),
              child: const Icon(Icons.tune_rounded, color: Pal.text, size: 22),
            ),
          ],
        ).animate().fadeIn(duration: 400.ms).slideX(begin: -0.05, end: 0),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Text(
              a.justRegistered
                  ? tr('home.welcome_new', {'name': name})
                  : tr('home.welcome_back', {'name': name}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: festive ? Festive.zariLight : Pal.text,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // The player's level; tap for the titles and how to earn XP.
          const Flexible(child: LevelChip()),
        ]).animate(delay: 100.ms).fadeIn(duration: 450.ms),
        const SizedBox(height: 2),
        Text(
          tr('home.tagline'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: festive ? _sandal : Pal.textDim,
            fontSize: 14,
          ),
        ).animate(delay: 150.ms).fadeIn(duration: 450.ms),
      ],
    );
  }
}

class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({
    required this.list,
    required this.onOpen,
    required this.banner,
    this.firstIsDaily = false,
  });
  final List<GameInfo> list;
  final ValueChanged<GameInfo> onOpen;

  /// Builds one page (classic glass banner or festive thali card).
  final Widget Function(GameInfo g, String label, VoidCallback onTap) banner;

  /// The first page is the game of the day (labelled so).
  final bool firstIsDaily;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  final _pc = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.list;
    if (l.length == 1) {
      return widget.banner(
        l.first,
        tr(widget.firstIsDaily ? 'home.game_of_the_day' : 'home.featured'),
        () => widget.onOpen(l.first),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: _Banner.height,
          child: PageView.builder(
            controller: _pc,
            itemCount: l.length,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: widget.banner(
                l[i],
                tr(i == 0 && widget.firstIsDaily ? 'home.game_of_the_day' : 'home.featured'),
                () => widget.onOpen(l[i]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < l.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page
                      ? AppThemeController.theme.highlight
                      : Pal.glassBorder,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Wide banner card for a featured game or the game of the day.
class _Banner extends StatelessWidget {
  const _Banner({required this.g, required this.label, required this.onTap});
  static const double height = 150;
  final GameInfo g;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppThemeController.theme;
    final levels = Rewards.levels(g.id);
    return SizedBox(
      height: height,
      child: GlassCard(
        key: const ValueKey('home_banner'),
        onTap: onTap,
        glow: g.color,
        blur: 0,
        radius: 26,
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            g.color.withValues(alpha: 0.6),
            t.accent.withValues(alpha: 0.35),
            t.bg1.withValues(alpha: 0.5),
          ],
        ),
        child: Row(
          children: [
            Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: Pal.accent(g.color),
                    boxShadow: [
                      BoxShadow(
                        color: g.color.withValues(alpha: 0.7),
                        blurRadius: 24,
                        spreadRadius: -2,
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                  child: g.emoji != null
                      ? Text(g.emoji!, style: const TextStyle(fontSize: 42))
                      : Icon(g.icon, size: 44, color: Colors.white),
                )
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .moveY(
                  begin: -3,
                  end: 3,
                  duration: 1800.ms,
                  curve: Curves.easeInOut,
                ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: t.highlight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: Color.lerp(t.highlight, Colors.black, 0.8),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    g.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    g.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Pal.text,
                      fontSize: 12.5,
                      height: 1.25,
                    ),
                  ),
                  if (levels > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      tr('home.levels_cleared', {'n': levels}),
                      style: const TextStyle(
                        color: Pal.gold,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.18),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({super.key, required this.g, required this.onTap});
  final GameInfo g;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (stat, isNew) = _statOf(g);
    return GlassCard(
      onTap: onTap,
      glow: g.color,
      blur: 0,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          g.color.withValues(alpha: 0.42),
          g.color.withValues(alpha: 0.10),
          Colors.black.withValues(alpha: 0.12),
        ],
      ),
      child: Column(
        children: [
          Align(
            alignment: Alignment.topRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: (isNew ? Pal.success : Pal.gold).withValues(
                    alpha: 0.6,
                  ),
                ),
              ),
              child: Text(
                stat,
                style: TextStyle(
                  color: isNew ? Pal.success : Pal.gold,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const Spacer(),
          Container(
            width: 66,
            height: 66,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: Pal.accent(g.color),
              boxShadow: [
                BoxShadow(
                  color: g.color.withValues(alpha: 0.6),
                  blurRadius: 20,
                  spreadRadius: -2,
                ),
              ],
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.4),
                width: 1.5,
              ),
            ),
            child: g.emoji != null
                ? Text(g.emoji!, style: const TextStyle(fontSize: 32))
                : Icon(g.icon, size: 34, color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(
            g.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            g.subtitle,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Pal.textDim,
              fontSize: 11.5,
              height: 1.25,
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

/// Sandalwood tone for secondary text on festive surfaces.
const _sandal = Color(0xFFF3D9B1);

/// Game emoji in a gradient disc surrounded by a painted mandala ring.
class _MandalaEmoji extends StatelessWidget {
  const _MandalaEmoji({required this.g, required this.size});
  final GameInfo g;
  final double size;

  @override
  Widget build(BuildContext context) {
    final inner = size * 0.6;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: MandalaRingPainter(color: g.color)),
          ),
          Container(
            width: inner,
            height: inner,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: Pal.accent(g.color),
              boxShadow: [
                BoxShadow(
                  color: g.color.withValues(alpha: 0.6),
                  blurRadius: 14,
                  spreadRadius: -2,
                ),
              ],
            ),
            child: g.emoji != null
                ? Text(g.emoji!, style: TextStyle(fontSize: inner * 0.56))
                : Icon(g.icon, size: inner * 0.6, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Festive game card: silk-saree body with a temple border, paisley pallu,
/// rangoli corners, zari edges and a mandala around the emoji.
class _FestiveGameCard extends StatelessWidget {
  const _FestiveGameCard({super.key, required this.g, required this.onTap});
  final GameInfo g;
  final VoidCallback onTap;

  static const double _band = 24;

  @override
  Widget build(BuildContext context) {
    final (stat, isNew) = _statOf(g);
    final t = AppThemeController.theme;
    return Pressable(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: g.color.withValues(alpha: 0.3),
              blurRadius: 24,
              spreadRadius: -6,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: CustomPaint(
          painter: SareeCardPainter(color: g.color, base: t.bg1, band: _band),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, _band + 4),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Festive.sindoor.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: (isNew ? Pal.success : Festive.zari).withValues(
                          alpha: 0.8,
                        ),
                      ),
                    ),
                    child: Text(
                      stat,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isNew ? Pal.success : Festive.zariLight,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                _MandalaEmoji(g: g, size: 78),
                const SizedBox(height: 6),
                Text(
                  g.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Flexible(
                  child: Text(
                    g.subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _sandal,
                      fontSize: 11.5,
                      height: 1.25,
                    ),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Festive "game of the day" / featured card: a decorated pooja thali with the
/// game in the centre, on a gota-lace framed banner.
class _ThaliBanner extends StatelessWidget {
  const _ThaliBanner({
    required this.g,
    required this.label,
    required this.onTap,
  });
  final GameInfo g;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppThemeController.theme;
    final levels = Rewards.levels(g.id);
    return SizedBox(
      height: _Banner.height,
      child: Pressable(
        key: const ValueKey('home_banner'),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: Festive.marigold.withValues(alpha: 0.3),
                blurRadius: 28,
                spreadRadius: -4,
              ),
            ],
          ),
          child: CustomPaint(
            painter: GotaFramePainter(color: g.color, base: t.bg1),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
              child: LayoutBuilder(
                builder: (context, box) {
                  final plate = math.min(
                    108.0,
                    math.min(box.maxHeight, box.maxWidth * 0.34),
                  );
                  return Row(
                    children: [
                      SizedBox.square(
                            dimension: plate,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: ThaliPainter(color: g.color),
                                  ),
                                ),
                                Container(
                                  width: plate * 0.48,
                                  height: plate * 0.48,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: Pal.accent(g.color),
                                    border: Border.all(
                                      color: Festive.zariLight,
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: g.color.withValues(alpha: 0.7),
                                        blurRadius: 14,
                                        spreadRadius: -2,
                                      ),
                                    ],
                                  ),
                                  child: g.emoji != null
                                      ? Text(
                                          g.emoji!,
                                          style: TextStyle(
                                            fontSize: plate * 0.26,
                                          ),
                                        )
                                      : Icon(
                                          g.icon,
                                          size: plate * 0.28,
                                          color: Colors.white,
                                        ),
                                ),
                              ],
                            ),
                          )
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .moveY(
                            begin: -2.5,
                            end: 2.5,
                            duration: 2000.ms,
                            curve: Curves.easeInOut,
                          ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Festive.marigold, Festive.haldi],
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Festive.zariLight.withValues(
                                    alpha: 0.8,
                                  ),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Festive.sindoor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              g.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Flexible(
                              child: Text(
                                g.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _sandal,
                                  fontSize: 12.5,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            if (levels > 0) ...[
                              const SizedBox(height: 4),
                              Text(
                                tr('home.levels_cleared', {'n': levels}),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Festive.zariLight,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: Festive.zariGradient,
                          boxShadow: [
                            BoxShadow(
                              color: Festive.zari.withValues(alpha: 0.5),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Festive.sindoor,
                          size: 24,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}


/// Big card for a featured (new / popular) game in the Arcade layout.
class _HeroCard extends StatelessWidget {
  const _HeroCard({super.key, required this.g, required this.width, required this.onTap});
  final GameInfo g;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = g.color;
    return Pressable(
      onTap: onTap,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(c, Colors.white, 0.12)!, c, Color.lerp(c, Colors.black, 0.45)!],
          ),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Stack(children: [
          Positioned(
            right: -10,
            bottom: -18,
            child: Text(g.emoji ?? '🎮', style: const TextStyle(fontSize: 110)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 110, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(10)),
                child: Text(tr('home.new_badge'), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
              ),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(g.title, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black38, blurRadius: 6)])),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: Text(g.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5, height: 1.25)),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Text(tr('home.play_now'), style: TextStyle(color: Color.lerp(c, Colors.black, 0.4), fontWeight: FontWeight.w900, fontSize: 13)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Compact square tile on a category shelf.
class _ShelfTile extends StatelessWidget {
  const _ShelfTile({super.key, required this.g, required this.onTap, this.rank});
  final GameInfo g;
  final VoidCallback onTap;

  /// Position on the "Top games" shelf (1 = most played).
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final c = g.color;
    return Pressable(
      onTap: onTap,
      child: SizedBox(
        width: 116,
        child: Column(children: [
          Container(
            width: 116,
            height: 100,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(c, Colors.white, 0.2)!, Color.lerp(c, Colors.black, 0.35)!],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
              boxShadow: [BoxShadow(color: c.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 5))],
            ),
            alignment: Alignment.center,
            child: Stack(clipBehavior: Clip.none, children: [
              Center(child: g.emoji != null ? Text(g.emoji!, style: const TextStyle(fontSize: 46)) : Icon(g.icon, color: Colors.white, size: 44)),
              if (rank != null)
                Positioned(
                  left: 8,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: rank! <= 3 ? Pal.gold : Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('#$rank', style: TextStyle(color: rank! <= 3 ? Colors.black : Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(g.title, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pal.text, fontSize: 13, fontWeight: FontWeight.w800, height: 1.15)),
        ]),
      ),
    );
  }
}
