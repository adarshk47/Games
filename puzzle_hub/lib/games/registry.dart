import 'package:flutter/material.dart';

import 'business/business_screen.dart';
import 'dominoes/dominoes_screen.dart';
import '../core/release_stage.dart';
import '../core/game_info.dart';
import 'arrow_maze/arrow_maze_screen.dart';
import 'ball_sort/ball_sort_screen.dart';
import 'block_puzzle/block_puzzle_screen.dart';
import 'brain_age/brain_age_screen.dart';
import 'bus_jam/bus_jam_screen.dart';
import 'chess/chess_screen.dart';
import 'flow_pairs/flow_pairs_screen.dart';
import 'focus_color/focus_color_screen.dart';
import 'game_2048/game_2048_screen.dart';
import 'hexa_sort/hexa_sort_screen.dart';
import 'ludo/ludo_screen.dart';
import 'maze_escape/maze_escape_screen.dart';
import 'memory_boost/memory_boost_screen.dart';
import 'minesweeper/minesweeper_screen.dart';
import 'mom_memory/mom_memory_screen.dart';
import 'screw_jam/screw_jam_screen.dart';
import 'sliding_puzzle/sliding_puzzle_screen.dart';
import 'snakes/snakes_screen.dart';
import 'sudoku/sudoku_screen.dart';
import 'tile_match/tile_match_screen.dart';
import 'four_row/four_row_screen.dart';
import 'nonogram/nonogram_screen.dart';
import 'raja_mantri/raja_mantri_screen.dart';
import 'solitaire/solitaire_screen.dart';
import 'water_pipes/water_pipes_screen.dart';

/// Games shown in the hub (only those with `enabled: true`).
/// Test builds can show hidden games too:
///   flutter build apk --debug --dart-define=SHOW_ALL_GAMES=true
/// Release builds never set it, so hidden games stay hidden there.
const bool kShowAllGames = bool.fromEnvironment('SHOW_ALL_GAMES');

/// Always at the very top of Home, in this order.
const kPinnedGames = ['arrow_maze', 'maze_escape'];

final List<GameInfo> games = [
  // Pinned games first, then those opened in this release, then the usual
  // order. (Firestore config/app.games can hide a game with 'off'.)
  for (final id in kPinnedGames)
    for (final g in allGames)
      if (g.id == id && (g.enabled || kShowAllGames) && !gameHidden(g.id)) g,
  for (final g in allGames)
    if ((g.enabled || kShowAllGames) &&
        !gameHidden(g.id) &&
        !kPinnedGames.contains(g.id) &&
        kStageNewGames.contains(g.id))
      g,
  for (final g in allGames)
    if ((g.enabled || kShowAllGames) &&
        !gameHidden(g.id) &&
        !kPinnedGames.contains(g.id) &&
        !kStageNewGames.contains(g.id))
      g,
];

/// Every game that exists in the codebase. To release a hidden game, flip its
/// `enabled` flag to true (and bump the version).
final List<GameInfo> allGames = [
  // Arrow Maze and Maze Escape first, then the new and popular games.
  GameInfo(
    id: 'arrow_maze',
    title: 'Arrow Maze',
    subtitle: 'Lambe arrows ko bahar nikalo',
    icon: Icons.alt_route_rounded,
    emoji: '➰',
    color: const Color(0xFF7C9CFF),
    builder: (_) => const ArrowMazeScreen(),
  ),
  GameInfo(
    id: 'maze_escape',
    title: 'Maze Escape',
    subtitle: 'Bhool-bhulaiya se sahi raasta dhoondo',
    icon: Icons.route_rounded,
    emoji: '🧭',
    color: const Color(0xFFFFC857),
    builder: (_) => const MazeEscapeScreen(),
  ),
  GameInfo(
    id: 'raja_mantri',
    title: 'Raja Mantri Chor Sipahi',
    subtitle: 'Draw a chit, find the thief!',
    icon: Icons.theater_comedy_rounded,
    emoji: '👑',
    color: const Color(0xFFD97706),
    featured: kStageNewGames.contains('raja_mantri'),
    comingSoon: gameComingSoon('raja_mantri'),
    builder: (_) => const RajaMantriScreen(),
  ),
  GameInfo(
    id: 'ludo',
    title: 'Ludo',
    subtitle: 'Classic Ludo – dosto, online ya computer ke saath',
    icon: Icons.casino_rounded,
    emoji: '🎲',
    color: const Color(0xFFE53935),
    featured: true,
    builder: (_) => const LudoScreen(),
  ),
  GameInfo(
    id: 'snakes',
    title: 'Saanp-Seedhi',
    subtitle: 'Saanp-Seedhi – dosto, online ya computer ke saath',
    icon: Icons.stairs_rounded,
    emoji: '🐍',
    color: const Color(0xFF43A047),
    featured: kStageNewGames.contains('snakes'),
    comingSoon: gameComingSoon('snakes'),
    builder: (_) => const SnakesScreen(),
  ),
  GameInfo(
    id: 'brain_age',
    title: 'Brain Age',
    subtitle: 'Aapka dimaag kitna jawaan hai? 5 chhote test',
    icon: Icons.psychology_rounded,
    emoji: '🧠',
    color: const Color(0xFFB794FF),
    featured: kStageNewGames.contains('brain_age'),
    comingSoon: gameComingSoon('brain_age'),
    builder: (_) => const BrainAgeScreen(),
  ),
  GameInfo(
    id: 'block_puzzle',
    title: 'Block Puzzle',
    subtitle: 'Blocks girao, lines saaf karo',
    icon: Icons.view_module_rounded,
    emoji: '🧱',
    color: const Color(0xFFFF6FB5),
    builder: (_) => const BlockPuzzleScreen(),
  ),
  GameInfo(
    id: 'ball_sort',
    title: 'Ball Sort',
    subtitle: 'Rang ke hisaab se sort karo',
    icon: Icons.science_rounded,
    emoji: '🧪',
    color: const Color(0xFF2EE6A8),
    builder: (_) => const BallSortScreen(),
  ),
  GameInfo(
    id: 'game_2048',
    title: '2048',
    subtitle: 'Tiles merge karke 2048 banao',
    icon: Icons.apps_rounded,
    emoji: '🔶',
    color: const Color(0xFFFB923C),
    builder: (_) => const Game2048Screen(),
  ),
  GameInfo(
    id: 'chess',
    title: 'Chess',
    subtitle: 'Blitz 2, 3, 5, 10 min',
    icon: Icons.castle_rounded,
    emoji: '♟️',
    color: const Color(0xFFE5E7EB),
    builder: (_) => const ChessScreen(),
  ),
  GameInfo(
    id: 'business',
    title: 'Business',
    subtitle: 'Buy cities, build hotels, collect rent',
    icon: Icons.business_center_rounded,
    emoji: '💼',
    color: const Color(0xFF2E7D32),
    featured: kStageNewGames.contains('business'),
    comingSoon: gameComingSoon('business'),
    builder: (_) => const BusinessScreen(),
  ),
  GameInfo(
    id: 'dominoes',
    title: 'Dominoes',
    subtitle: 'Classic Dominoes vs computer',
    icon: Icons.view_agenda_rounded,
    emoji: '🁫',
    color: const Color(0xFF0E9F6E),
    featured: true,
    builder: (_) => const DominoesScreen(),
  ),
  GameInfo(
    id: 'memory_boost',
    title: 'Memory Boost',
    subtitle: 'Yaaddasht tez karo',
    icon: Icons.psychology_rounded,
    emoji: '🧠',
    color: const Color(0xFFB794FF),
    builder: (_) => const MemoryBoostScreen(),
  ),
  GameInfo(
    id: 'flow_pairs',
    title: 'Flow',
    subtitle: 'Same rang ke dots jodo',
    icon: Icons.timeline_rounded,
    emoji: '🔗',
    color: const Color(0xFF5EEAD4),
    builder: (_) => const FlowPairsScreen(),
  ),
  GameInfo(
    id: 'sliding_puzzle',
    title: 'Sliding Puzzle',
    subtitle: 'Tiles ko sahi order mein lagao',
    icon: Icons.grid_view_rounded,
    emoji: '🧩',
    color: const Color(0xFFB794FF),
    builder: (_) => const SlidingPuzzleScreen(),
  ),
  GameInfo(
    id: 'minesweeper',
    title: 'Minesweeper',
    subtitle: 'Mines bachakar board saaf karo',
    icon: Icons.flag_rounded,
    emoji: '💣',
    color: const Color(0xFFFB923C),
    builder: (_) => const MinesweeperScreen(),
  ),
  GameInfo(
    id: 'screw_jam',
    title: 'Screw Jam',
    subtitle: 'Screws nikalo, plates girao',
    icon: Icons.hardware_rounded,
    emoji: '🔩',
    color: const Color(0xFF94A3B8),
    builder: (_) => const ScrewJamScreen(),
  ),
  GameInfo(
    id: 'bus_jam',
    title: 'Bus Jam',
    subtitle: 'Passengers ko sahi bus mein bithao',
    icon: Icons.directions_bus_rounded,
    emoji: '🚌',
    color: const Color(0xFFF59E0B),
    builder: (_) => const BusJamScreen(),
  ),
  GameInfo(
    id: 'tile_match',
    title: 'Tile Match',
    subtitle: 'Teen jaise tiles jodo',
    icon: Icons.style_rounded,
    emoji: '🀄',
    color: const Color(0xFF34D399),
    builder: (_) => const TileMatchScreen(),
  ),
  GameInfo(
    id: 'hexa_sort',
    title: 'Hexa Sort',
    subtitle: 'Hexagon stacks rang se jodo',
    icon: Icons.hexagon_rounded,
    emoji: '⬢',
    color: const Color(0xFFF472B6),
    builder: (_) => const HexaSortScreen(),
  ),
  GameInfo(
    id: 'sudoku',
    title: 'Sudoku',
    subtitle: 'Classic number puzzle',
    icon: Icons.grid_on_rounded,
    emoji: '🔢',
    color: const Color(0xFF4DA8FF),
    builder: (_) => const SudokuScreen(),
  ),
  GameInfo(
    id: 'focus_color',
    title: 'Focus Colors',
    subtitle: 'Dimag ko tez aur focused rakho',
    icon: Icons.palette_rounded,
    emoji: '🎨',
    color: const Color(0xFF5EEAD4),
    builder: (_) => const FocusColorScreen(),
  ),
  // Last in the list (calm games for mothers-to-be).
  GameInfo(
    id: 'mom_memory',
    title: 'Mom Memory',
    subtitle: 'Garbhavastha ke liye shaant memory games',
    icon: Icons.favorite_rounded,
    emoji: '🤰',
    color: const Color(0xFFFF8FB8),
    featured: kStageNewGames.contains('mom_memory'),
    comingSoon: gameComingSoon('mom_memory'),
    builder: (_) => const MomMemoryScreen(),
  ),
  GameInfo(
    id: 'four_row',
    title: '4 in a Row',
    subtitle: 'Line up four discs – vs computer or a friend',
    icon: Icons.grid_4x4_rounded,
    emoji: '🔴',
    color: const Color(0xFFEF4444),
    featured: kStageNewGames.contains('four_row'),
    comingSoon: gameComingSoon('four_row'),
    builder: (_) => const FourRowScreen(),
  ),
  GameInfo(
    id: 'solitaire',
    title: 'Solitaire',
    subtitle: 'Classic card patience – tap to play',
    icon: Icons.style_rounded,
    emoji: '🃏',
    color: const Color(0xFF16A34A),
    featured: kStageNewGames.contains('solitaire'),
    comingSoon: gameComingSoon('solitaire'),
    builder: (_) => const SolitaireScreen(),
  ),
  GameInfo(
    id: 'nonogram',
    title: 'Nonogram',
    subtitle: 'Picture logic – number clues, hidden art',
    icon: Icons.grid_on_rounded,
    emoji: '🖼️',
    color: const Color(0xFF8B5CF6),
    featured: kStageNewGames.contains('nonogram'),
    comingSoon: gameComingSoon('nonogram'),
    builder: (_) => const NonogramScreen(),
  ),
  GameInfo(
    id: 'water_pipes',
    title: 'Water Connect',
    subtitle: 'Turn the pipes, bring water to every house',
    icon: Icons.water_drop_rounded,
    emoji: '💧',
    color: const Color(0xFF0EA5E9),
    featured: kStageNewGames.contains('water_pipes'),
    comingSoon: gameComingSoon('water_pipes'),
    builder: (_) => const WaterPipesScreen(),
  ),
];
