import 'dart:math' as math;

/// The four paper chits (parchi) and what they are worth.
enum RmRole {
  raja(1000),
  mantri(800),
  sipahi(500),
  chor(0);

  const RmRole(this.points);
  final int points;
}

/// The face a suspect shows while the Mantri looks at them.
enum RmFace { calm, nervous, smile }

/// How well the computer players hide (and read) faces.
enum RmLevel { easy, medium, hard }

enum RmPhase { pick, face, guess, result, over }

/// Raja Mantri Chor Sipahi: four players draw a chit each. Raja and Mantri
/// open theirs; the Mantri must find the Chor among the other two. Right:
/// the Mantri keeps 800. Wrong: the Chor takes the 800.
///
/// Seats 0..[humans]-1 are people on this phone (or, [online], on their own
/// phones), the rest computer players.
/// Pure Dart, no Flutter.
class RmGame {
  RmGame({this.humans = 1, this.rounds = 10, this.level = RmLevel.easy, math.Random? rng, this.online = false})
      : assert(humans >= 1 && humans <= 4),
        _r = rng ?? math.Random() {
    for (var s = 0; s < 4; s++) {
      final f = List.of(RmFace.values)..shuffle(_r);
      _chorFace.add(f[0]);
      _sipahiFace.add(f[1]);
    }
    _deal();
  }

  /// Rebuilds an online game from its [seed] and the moves so far.
  factory RmGame.replay({required int players, required int seed, required Iterable<int> log, int rounds = 10}) {
    final g = RmGame(humans: players, rounds: rounds, level: RmLevel.medium, rng: math.Random(seed), online: true);
    for (final v in log) {
      if (!g.act(v)) break;
    }
    return g;
  }

  /// Online moves are ints `seat * 10 + code`: 0-3 chit, 4-6 face, 7-8 the
  /// first / second suspect, 9 next round.
  static const nextCode = 9;
  static int pickMove(int seat, int chit) => seat * 10 + chit;
  static int faceMove(int seat, RmFace f) => seat * 10 + 4 + f.index;
  int accuseMove(int seat, int suspect) => seat * 10 + 7 + suspects.indexOf(suspect);

  bool act(int v) {
    final s = v ~/ 10, k = v % 10;
    if (v < 0 || s >= humans) return false;
    if (k == nextCode) {
      botGuess();
      return next();
    }
    if (k < 4) return picker == s && pick(k);
    if (k < 7) return showFace(RmFace.values[k - 4], s);
    return phase == RmPhase.guess && mantri == s && accuse(suspects[k - 7]);
  }

  /// A computer Mantri makes up its mind (the same on every phone).
  bool botGuess() => phase == RmPhase.guess && isBot(mantri) && accuse(botAccuse());

  /// The people everybody is waiting for.
  List<int> get waiting => switch (phase) {
        RmPhase.pick => [?picker],
        RmPhase.face => [for (final s in suspects) if (!isBot(s) && faces[s] == null) s],
        RmPhase.guess => [if (!isBot(mantri)) mantri],
        _ => const [],
      };

  final bool online;
  final int humans, rounds;
  final RmLevel level;
  final math.Random _r;

  /// Every computer player has a habit: the face it shows most as Chor and
  /// the one as Sipahi. Watching them for a few rounds pays off.
  final List<RmFace> _chorFace = [], _sipahiFace = [];

  int round = 1;
  RmPhase phase = RmPhase.pick;
  final List<int> scores = List.filled(4, 0);

  /// Role under each of the four chits on the table.
  List<RmRole> chits = const [];

  /// Chit taken by each seat (null: not yet).
  List<int?> chitOf = List.filled(4, null);

  /// Face shown by each suspect this round.
  List<RmFace?> faces = List.filled(4, null);

  /// Seat the Mantri accused, and whether it was the Chor.
  int? accused;
  bool caught = false;

  /// What every seat got in the finished round.
  List<int> gained = List.filled(4, 0);

  /// seen[seat][face] = (times Chor, times Sipahi) over the finished rounds.
  final List<Map<RmFace, (int, int)>> seen = List.generate(4, (_) => {});

  bool isBot(int seat) => seat >= humans;
  RmRole? roleOf(int seat) => chitOf[seat] == null ? null : chits[chitOf[seat]!];
  int seatOf(RmRole r) => chitOf.indexWhere((c) => c != null && chits[c] == r);
  int get raja => seatOf(RmRole.raja);
  int get mantri => seatOf(RmRole.mantri);

  /// The two hidden players the Mantri has to choose from.
  List<int> get suspects => [for (var s = 0; s < 4; s++) if (roleOf(s) == RmRole.sipahi || roleOf(s) == RmRole.chor) s];

  /// The person who draws next (a different one starts each round), or null.
  int? get picker {
    if (phase != RmPhase.pick) return null;
    for (var i = 0; i < humans; i++) {
      final s = (round - 1 + i) % humans;
      if (chitOf[s] == null) return s;
    }
    return null;
  }

  void _deal() {
    chits = List.of(RmRole.values)..shuffle(_r);
    chitOf = List.filled(4, null);
    faces = List.filled(4, null);
    gained = List.filled(4, 0);
    accused = null;
    caught = false;
    phase = RmPhase.pick;
  }

  /// [picker] takes chit [c]. After the last person the computer players
  /// take the rest.
  bool pick(int c) {
    final s = picker;
    if (s == null || c < 0 || c > 3 || chitOf.contains(c)) return false;
    chitOf[s] = c;
    if (picker != null) return true;
    final rest = [for (var i = 0; i < 4; i++) if (!chitOf.contains(i)) i]..shuffle(_r);
    for (var b = humans; b < 4; b++) {
      chitOf[b] = rest.removeLast();
    }
    for (final x in suspects) {
      if (isBot(x)) faces[x] = _botFace(x);
    }
    // Alone against the computer and online you choose your own face.
    // Friends around one phone see each other: there the real faces count.
    phase = (online || humans == 1) && suspects.any((x) => !isBot(x)) ? RmPhase.face : RmPhase.guess;
    return true;
  }

  RmFace _botFace(int s) {
    final habit = roleOf(s) == RmRole.chor ? _chorFace[s] : _sipahiFace[s];
    final keep = const [75, 60, 45][level.index];
    return _r.nextInt(100) < keep ? habit : RmFace.values[_r.nextInt(3)];
  }

  bool showFace(RmFace f, [int seat = 0]) {
    if (phase != RmPhase.face || isBot(seat) || !suspects.contains(seat) || faces[seat] != null) return false;
    faces[seat] = f;
    if (suspects.every((x) => faces[x] != null)) phase = RmPhase.guess;
    return true;
  }

  /// Whom a computer Mantri accuses. It learns from the faces you made in
  /// earlier rounds (not on easy), so do not always look the same as Chor.
  int botAccuse() {
    final s = suspects;
    final follow = const [0, 60, 100][level.index];
    if (_r.nextInt(100) < follow) {
      // Most likely Chor by past faces, 0.5 = no idea.
      double p(int seat) {
        final (c, n) = seen[seat][faces[seat]] ?? (0, 0);
        return (c + 1) / (c + n + 2);
      }

      final a = p(s[0]) - p(s[1]);
      if (a.abs() > 0.01) return a > 0 ? s[0] : s[1];
    }
    return s[_r.nextInt(2)];
  }

  /// The Mantri accuses [seat]; the round is scored.
  bool accuse(int seat) {
    if (phase != RmPhase.guess || !suspects.contains(seat)) return false;
    accused = seat;
    caught = roleOf(seat) == RmRole.chor;
    for (var s = 0; s < 4; s++) {
      gained[s] = switch (roleOf(s)!) {
        RmRole.mantri => caught ? RmRole.mantri.points : 0,
        RmRole.chor => caught ? 0 : RmRole.mantri.points,
        final r => r.points,
      };
      scores[s] += gained[s];
      final f = faces[s];
      if (f != null) {
        final (c, n) = seen[s][f] ?? (0, 0);
        seen[s][f] = roleOf(s) == RmRole.chor ? (c + 1, n) : (c, n + 1);
      }
    }
    phase = RmPhase.result;
    return true;
  }

  /// Next round, or the end of the game.
  bool next() {
    if (phase != RmPhase.result) return false;
    if (round >= rounds) {
      phase = RmPhase.over;
    } else {
      round++;
      _deal();
    }
    return true;
  }

  /// Seats from the highest score down.
  List<int> get ranking => [0, 1, 2, 3]..sort((a, b) => scores[b] != scores[a] ? scores[b].compareTo(scores[a]) : a.compareTo(b));
}
