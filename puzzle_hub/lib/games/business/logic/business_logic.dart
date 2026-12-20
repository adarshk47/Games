import 'dart:math' as math;

/// Business (Vyapar) rules engine – pure Dart, shared by offline and (later)
/// online games. Dice and card order come from the game seed, so replaying
/// the same action log always gives the same game on every phone.
///
/// Board: 36 squares. 0 Start, 9 Jail, 18 Club (rest), 27 Go to Jail.
enum Sq { start, city, transport, utility, kismat, khazana, tax, jail, club, goJail }

class Square {
  const Square(this.kind, {this.group = -1, this.price = 0, this.amount = 0});
  final Sq kind;

  /// Colour group of a city (0..7).
  final int group;
  final int price;

  /// Tax to pay.
  final int amount;

  bool get ownable => kind == Sq.city || kind == Sq.transport || kind == Sq.utility;
}

class Biz {
  static const size = 36;
  static const jail = 9;
  static const startMoney = 15000;
  static const salary = 1500;
  static const transportPrice = 2000;
  static const utilityPrice = 1500;
  static const groupPrice = [600, 1000, 1400, 1800, 2200, 2600, 3000, 3800];

  static final List<Square> board = () {
    Square c(int g) => Square(Sq.city, group: g, price: groupPrice[g]);
    const t = Square(Sq.transport, price: transportPrice);
    const u = Square(Sq.utility, price: utilityPrice);
    const k = Square(Sq.kismat);
    const kh = Square(Sq.khazana);
    return [
      const Square(Sq.start), c(0), kh, c(0), const Square(Sq.tax, amount: 1000), t, c(1), k, c(1), //
      const Square(Sq.jail), c(2), u, c(2), c(2), t, c(3), kh, c(3), //
      const Square(Sq.club), c(4), k, c(4), c(4), t, c(5), u, c(5), //
      const Square(Sq.goJail), c(6), c(6), const Square(Sq.tax, amount: 500), c(6), t, k, c(7), c(7),
    ];
  }();

  /// Squares of a city group.
  static List<int> groupSquares(int g) => [
        for (var i = 0; i < size; i++)
          if (board[i].kind == Sq.city && board[i].group == g) i,
      ];

  /// Cost of one house (4th level = hotel) on a city.
  static int houseCost(int sq) => board[sq].price ~/ 2;

  /// Rent multipliers for 0..3 houses and a hotel (level 4).
  static const _rentLevels = [1, 5, 15, 30, 45];

  static const kismatCards = 10;
  static const khazanaCards = 10;

  /// Extra cards per pile, the jail fee and how often the market changes in
  /// a [BusinessGame.plus] game.
  static const plusCards = 5;
  static const jailFee = 500;
  static const newsEvery = 4;
}

/// Market news of a plus game, in force for one round: [festival] city rents
/// double, [sale] houses at half price, [strike] transport is free to land
/// on, [bonus] double salary at Start, [taxFree] no taxes.
enum BizNews { festival, sale, strike, bonus, taxFree }

enum Phase { roll, buy, over }

/// One move. Encoded as an int for online logs: `seat * 1000 + code`.
/// Codes: 0 roll, 1 buy, 2 skip buying, 3 pay to leave jail, 100+sq build, 200+sq sell a house.
class BizAction {
  const BizAction(this.seat, this.code);
  const BizAction.roll(this.seat) : code = 0;
  const BizAction.buy(this.seat) : code = 1;
  const BizAction.skip(this.seat) : code = 2;
  const BizAction.payJail(this.seat) : code = 3;
  BizAction.build(this.seat, int sq) : code = 100 + sq;
  BizAction.sell(this.seat, int sq) : code = 200 + sq;
  final int seat, code;

  int toInt() => seat * 1000 + code;
  static BizAction fromInt(int v) => BizAction(v ~/ 1000, v % 1000);
}

/// What the last action did (for messages, sounds and animation).
class BizEvent {
  BizEvent(this.seat);
  final int seat;
  int? d1, d2;
  int? from, to;
  bool passedStart = false;
  bool toJail = false;
  bool jailWait = false;
  int? paid; // money paid (rent / tax / card)
  int? paidTo; // seat that received rent
  int? got; // money received
  int? card; // card shown: kismat 0..9 or khazana 100..109
  bool bought = false;
  bool built = false;
  bool sold = false;
  bool bankrupt = false;
  int? jackpot; // Club jackpot won
  bool startBonus = false; // landed exactly on Start
  bool jailPaid = false;
  int? dealWith; // seat that sold a property to this one
}

class BusinessGame {
  BusinessGame({required this.players, required this.seed, this.maxRounds = 0, this.plus = false})
      : money = List.filled(players, Biz.startMoney),
        pos = List.filled(players, 0),
        jailTurns = List.filled(players, 0),
        out = List.filled(players, false) {
    assert(players >= 2 && players <= 4);
    final r = math.Random(seed ^ 0x5eed);
    final extra = plus ? Biz.plusCards : 0;
    _kismat = List.generate(Biz.kismatCards + extra, (i) => i)..shuffle(r);
    _khazana = List.generate(Biz.khazanaCards + extra, (i) => i)..shuffle(r);
  }

  final int players, seed;

  /// 0 = play until one player is left; otherwise the richest player after
  /// this many rounds wins.
  final int maxRounds;

  /// The richer rules: Club jackpot, market news, deals between players,
  /// paying to leave jail and extra cards. Online games stay without them –
  /// every phone must play by the same rules, also older app versions.
  final bool plus;

  /// Taxes, fees and fines waiting on the Club square.
  int pot = 0;
  BizNews? news;

  final List<int> money, pos, jailTurns;
  final List<bool> out;

  /// Owner seat per square (-1 = bank) and houses (0..4, 4 = hotel).
  final List<int> owner = List.filled(Biz.size, -1);
  final List<int> houses = List.filled(Biz.size, 0);

  final List<BizAction> log = [];
  late final List<int> _kismat, _khazana;
  int _kismatNext = 0, _khazanaNext = 0;

  int turn = 0;
  int round = 1;
  Phase phase = Phase.roll;
  int _rolls = 0; // dice thrown so far (drives the dice sequence)
  int _doubles = 0; // doubles in a row this turn
  bool _again = false; // threw a double: same player rolls again
  BizEvent last = BizEvent(0);

  int? get winner {
    if (phase != Phase.over) return null;
    final alive = [for (var i = 0; i < players; i++) if (!out[i]) i];
    if (alive.length == 1) return alive.first;
    var best = alive.first;
    for (final p in alive) {
      if (worth(p) > worth(best)) best = p;
    }
    return best;
  }

  /// Dice for roll number [n] (same on every phone).
  (int, int) diceAt(int n) {
    final r = math.Random(seed * 7919 + n * 104729);
    return (1 + r.nextInt(6), 1 + r.nextInt(6));
  }

  /// Cash + property prices + houses built (for "richest wins").
  int worth(int p) {
    var w = money[p];
    for (var s = 0; s < Biz.size; s++) {
      if (owner[s] == p) w += Biz.board[s].price + houses[s] * Biz.houseCost(s);
    }
    return w;
  }

  bool ownsGroup(int p, int g) => Biz.groupSquares(g).every((s) => owner[s] == p);

  int ownedOfKind(int p, Sq k) => [for (var s = 0; s < Biz.size; s++) if (owner[s] == p && Biz.board[s].kind == k) s].length;

  /// Rent for landing on [sq] with dice total [roll].
  int rent(int sq, int roll) {
    final b = Biz.board[sq];
    final o = owner[sq];
    if (o < 0) return 0;
    switch (b.kind) {
      case Sq.city:
        final base = b.price ~/ 10 * (news == BizNews.festival ? 2 : 1);
        if (houses[sq] == 0) return ownsGroup(o, b.group) ? base * 2 : base;
        return base * Biz._rentLevels[houses[sq]];
      case Sq.transport:
        if (news == BizNews.strike) return 0;
        return 250 * (1 << (ownedOfKind(o, Sq.transport) - 1));
      case Sq.utility:
        return roll * (ownedOfKind(o, Sq.utility) == 2 ? 100 : 40);
      default:
        return 0;
    }
  }

  /// What a house costs right now (half price during a [BizNews.sale]).
  int buildCost(int sq) => news == BizNews.sale ? Biz.houseCost(sq) ~/ 2 : Biz.houseCost(sq);

  /// Squares where [p] may build now (whole group owned, below a hotel).
  List<int> buildable(int p) => [
        for (var s = 0; s < Biz.size; s++)
          if (owner[s] == p && Biz.board[s].kind == Sq.city && houses[s] < 4 && ownsGroup(p, Biz.board[s].group) && money[p] >= buildCost(s)) s,
      ];

  bool apply(BizAction a) {
    if (phase == Phase.over || a.seat != turn || out[a.seat]) return false;
    final ok = switch (a.code) {
      0 => phase == Phase.roll && _roll(a.seat),
      1 => phase == Phase.buy && _buy(a.seat),
      2 => phase == Phase.buy && _skip(a.seat),
      3 => phase == Phase.roll && _payJail(a.seat),
      >= 100 && < 100 + Biz.size => phase == Phase.roll && _build(a.seat, a.code - 100),
      >= 200 && < 200 + Biz.size => phase == Phase.roll && _sell(a.seat, a.code - 200),
      _ => false,
    };
    if (ok) log.add(a);
    return ok;
  }

  static BusinessGame replay({required int players, required int seed, int maxRounds = 0, required Iterable<BizAction> actions}) {
    final g = BusinessGame(players: players, seed: seed, maxRounds: maxRounds);
    for (final a in actions) {
      g.apply(a);
    }
    return g;
  }

  // ------------------------------------------------------------------ moves

  bool _roll(int p) {
    final e = last = BizEvent(p);
    final (d1, d2) = diceAt(_rolls++);
    e
      ..d1 = d1
      ..d2 = d2;
    if (jailTurns[p] > 0) {
      // One turn in jail: this roll only releases you.
      jailTurns[p] = 0;
      e.jailWait = true;
      _nextTurn();
      return true;
    }
    final dbl = d1 == d2;
    _doubles = dbl ? _doubles + 1 : 0;
    if (_doubles == 3) {
      _toJail(p, e);
      _nextTurn();
      return true;
    }
    _again = dbl;
    _moveBy(p, d1 + d2, e);
    _land(p, d1 + d2, e);
    if (phase == Phase.roll) _finishMove(p);
    return true;
  }

  void _moveBy(int p, int steps, BizEvent e) {
    e.from = pos[p];
    final to = (pos[p] + steps) % Biz.size;
    if (steps > 0 && to < pos[p]) {
      money[p] += salaryNow;
      e.passedStart = true;
    }
    pos[p] = to;
    e.to = to;
  }

  void _moveTo(int p, int to, BizEvent e, {bool salary = true}) {
    if (salary && to < pos[p]) {
      money[p] += salaryNow;
      e.passedStart = true;
    }
    e.from ??= pos[p];
    pos[p] = to;
    e.to = to;
  }

  int get salaryNow => news == BizNews.bonus ? Biz.salary * 2 : Biz.salary;

  void _toJail(int p, BizEvent e) {
    e.from ??= pos[p];
    pos[p] = Biz.jail;
    e.to = Biz.jail;
    jailTurns[p] = 1;
    e.toJail = true;
    _again = false;
    _doubles = 0;
  }

  /// Resolves the square [p] landed on. May switch to the buy phase.
  void _land(int p, int roll, BizEvent e, {int depth = 0}) {
    final sq = pos[p];
    final b = Biz.board[sq];
    switch (b.kind) {
      case Sq.city:
      case Sq.transport:
      case Sq.utility:
        final o = owner[sq];
        if (o < 0) {
          phase = money[p] >= b.price ? Phase.buy : Phase.roll;
        } else if (o != p) {
          final r = rent(sq, roll);
          _pay(p, r, to: o, e: e);
        }
      case Sq.tax:
        if (news != BizNews.taxFree) _pay(p, b.amount, e: e);
      case Sq.goJail:
        _toJail(p, e);
      case Sq.kismat:
        if (depth == 0) _card(p, kismat: true, roll: roll, e: e);
      case Sq.khazana:
        if (depth == 0) _card(p, kismat: false, roll: roll, e: e);
      case Sq.club:
        if (pot > 0) {
          money[p] += pot;
          e.jackpot = pot;
          pot = 0;
        }
      case Sq.start:
        if (plus) {
          money[p] += Biz.salary;
          e.startBonus = true;
        }
      case Sq.jail:
        break;
    }
  }

  void _card(int p, {required bool kismat, required int roll, required BizEvent e}) {
    final id = kismat ? _kismat[_kismatNext++ % _kismat.length] : _khazana[_khazanaNext++ % _khazana.length];
    e.card = kismat ? id : 100 + id;
    void gain(int v) {
      money[p] += v;
      e.got = (e.got ?? 0) + v;
    }

    if (kismat) {
      switch (id) {
        case 0: // advance to Start
          _moveTo(p, 0, e);
        case 1:
          _toJail(p, e);
        case 2:
          gain(2000);
        case 3:
          _pay(p, 300, e: e);
        case 4: // nearest transport
          var s = pos[p];
          while (Biz.board[s].kind != Sq.transport) {
            s = (s + 1) % Biz.size;
          }
          _moveTo(p, s, e);
          _land(p, roll, e, depth: 1);
        case 5: // back 3 squares
          e.from ??= pos[p];
          pos[p] = (pos[p] - 3 + Biz.size) % Biz.size;
          e.to = pos[p];
          _land(p, roll, e, depth: 1);
        case 6: // repairs
          var cost = 0;
          for (var s = 0; s < Biz.size; s++) {
            if (owner[s] == p) cost += houses[s] == 4 ? 1000 : houses[s] * 250;
          }
          if (cost > 0) _pay(p, cost, e: e);
        case 7: // birthday: everyone pays 200
          for (var q = 0; q < players; q++) {
            if (q != p && !out[q]) {
              final paid = _collect(q, 200, p);
              e.got = (e.got ?? 0) + paid;
            }
          }
        case 8:
          gain(1000);
        case 10: // film shooting: 300 per property
          gain(300 * owner.where((o) => o == p).length);
        case 11: // a free house on a full colour group, or cash
          final free = [
            for (var s = 0; s < Biz.size; s++)
              if (owner[s] == p && Biz.board[s].kind == Sq.city && houses[s] < 4 && ownsGroup(p, Biz.board[s].group)) s,
          ];
          if (free.isEmpty) {
            gain(1000);
          } else {
            houses[free.reduce((a, b) => houses[a] <= houses[b] ? a : b)]++;
          }
        case 12: // straight to the Club and its jackpot
          _moveTo(p, 18, e, salary: false);
          _land(p, roll, e, depth: 1);
        case 13: // share market falls: a tenth of the cash
          _pay(p, money[p] ~/ 10, e: e);
        case 14: // the richest other player gives 500
          final others = [for (var q = 0; q < players; q++) if (q != p && !out[q]) q]..sort((a, b) => money[b].compareTo(money[a]));
          e.got = (e.got ?? 0) + _collect(others.first, 500, p);
        default:
          _pay(p, 500, e: e);
      }
    } else {
      switch (id) {
        case 0:
          gain(2000);
        case 1:
          _pay(p, 500, e: e);
        case 2:
          gain(500);
        case 3:
          _pay(p, 1000, e: e);
        case 4:
          gain(800);
        case 5:
          _toJail(p, e);
        case 6:
          _moveTo(p, 0, e);
        case 7: // pay every player 100
          for (var q = 0; q < players; q++) {
            if (q != p && !out[q]) _pay(p, 100, to: q, e: e);
          }
        case 8:
          gain(1500);
        case 10:
          gain(1200);
        case 11: // electricity bill: 100 per property
          _pay(p, 100 * owner.where((o) => o == p).length, e: e);
        case 12: // your team won: everyone pays 300
          for (var q = 0; q < players; q++) {
            if (q != p && !out[q]) e.got = (e.got ?? 0) + _collect(q, 300, p);
          }
        case 13: // bank interest: a tenth of the cash, at most 2000
          gain(math.min(2000, money[p] ~/ 10));
        case 14: // donation
          _pay(p, 400, e: e);
        default:
          gain(250);
      }
    }
  }

  /// [p] pays [amount] to [to] (or the bank), selling houses / properties to
  /// the bank at half price if needed. Goes bankrupt if that is not enough.
  void _pay(int p, int amount, {int? to, required BizEvent e}) {
    if (out[p] || amount <= 0) return;
    _raise(p, amount);
    final paid = math.min(amount, money[p]);
    money[p] -= paid;
    if (to != null) {
      money[to] += paid;
    } else if (plus) {
      pot += paid;
    }
    e
      ..paid = (e.paid ?? 0) + paid
      ..paidTo = to;
    if (paid < amount) _bankrupt(p, e);
  }

  /// Like [_pay] for someone else paying [p] (card "birthday"); returns paid.
  int _collect(int from, int amount, int p) {
    _raise(from, amount);
    final paid = math.min(amount, money[from]);
    money[from] -= paid;
    money[p] += paid;
    if (paid < amount) {
      _bankrupt(from, BizEvent(from));
    }
    return paid;
  }

  /// Sells houses (cheapest first), then properties, at half price until
  /// [p] has [amount] in cash.
  void _raise(int p, int amount) {
    while (money[p] < amount) {
      final withHouses = [for (var s = 0; s < Biz.size; s++) if (owner[s] == p && houses[s] > 0) s];
      if (withHouses.isNotEmpty) {
        withHouses.sort((a, b) => Biz.houseCost(a).compareTo(Biz.houseCost(b)));
        final s = withHouses.first;
        houses[s]--;
        money[p] += Biz.houseCost(s) ~/ 2;
        continue;
      }
      final owned = [for (var s = 0; s < Biz.size; s++) if (owner[s] == p) s];
      if (owned.isEmpty) return;
      owned.sort((a, b) => Biz.board[a].price.compareTo(Biz.board[b].price));
      final s = owned.first;
      owner[s] = -1;
      money[p] += Biz.board[s].price ~/ 2;
    }
  }

  void _bankrupt(int p, BizEvent e) {
    out[p] = true;
    money[p] = 0;
    for (var s = 0; s < Biz.size; s++) {
      if (owner[s] == p) {
        owner[s] = -1;
        houses[s] = 0;
      }
    }
    if (p == e.seat) e.bankrupt = true;
    if (out.where((x) => !x).length <= 1) phase = Phase.over;
  }

  bool _buy(int p) {
    final s = pos[p];
    final price = Biz.board[s].price;
    if (owner[s] >= 0 || money[p] < price) return false;
    money[p] -= price;
    owner[s] = p;
    last = BizEvent(p)
      ..bought = true
      ..to = s;
    phase = Phase.roll;
    _finishMove(p);
    return true;
  }

  bool _skip(int p) {
    last = BizEvent(p)..to = pos[p];
    phase = Phase.roll;
    _finishMove(p);
    return true;
  }

  bool _payJail(int p) {
    if (!plus || jailTurns[p] == 0 || money[p] < Biz.jailFee) return false;
    money[p] -= Biz.jailFee;
    pot += Biz.jailFee;
    jailTurns[p] = 0;
    last = BizEvent(p)
      ..jailPaid = true
      ..to = pos[p];
    return true;
  }

  // ------------------------------------------------------------------ deals

  /// Properties [p] could buy from other players now (nothing built in the
  /// colour group).
  List<int> dealable(int p) => [
        if (plus)
          for (var s = 0; s < Biz.size; s++)
            if (owner[s] >= 0 && owner[s] != p && !(Biz.board[s].kind == Sq.city && Biz.groupSquares(Biz.board[s].group).any((x) => houses[x] > 0))) s,
      ];

  /// The least the owner of [sq] (a computer player) sells it to [buyer] for:
  /// more when it would complete the buyer's colours or break the owner's.
  int askingPrice(int sq, int buyer) {
    final b = Biz.board[sq];
    var times = 15; // tenths of the price
    if (b.kind == Sq.city) {
      final group = Biz.groupSquares(b.group);
      if (group.every((s) => s == sq || owner[s] == buyer)) times = 25;
      final mine = group.where((s) => owner[s] == owner[sq]).length;
      if (mine == group.length) times = 40;
    } else {
      times = 20;
    }
    return b.price * times ~/ 10;
  }

  /// [buyer] (to move, before rolling) gets [sq] from its owner for [price].
  /// Offline only: deals are not part of the action [log].
  bool deal(int buyer, int sq, int price) {
    if (phase != Phase.roll || price <= 0 || money[buyer] < price || out[buyer] || !dealable(buyer).contains(sq)) return false;
    final from = owner[sq];
    money[buyer] -= price;
    money[from] += price;
    owner[sq] = buyer;
    last = BizEvent(buyer)
      ..dealWith = from
      ..paid = price
      ..to = sq;
    return true;
  }

  /// What computer player [p] would offer the human ([human]) for the one
  /// city missing from its colours; null when there is no such deal.
  (int sq, int price)? botOffer(int p, {int human = 0}) {
    for (final s in dealable(p).reversed) {
      final b = Biz.board[s];
      if (owner[s] != human || b.kind != Sq.city) continue;
      if (!Biz.groupSquares(b.group).every((x) => x == s || owner[x] == p)) continue;
      final price = b.price * 2;
      if (money[p] - price >= 1500) return (s, price);
    }
    return null;
  }

  bool _build(int p, int s) {
    if (!buildable(p).contains(s)) return false;
    money[p] -= buildCost(s);
    houses[s]++;
    last = BizEvent(p)
      ..built = true
      ..to = s;
    return true;
  }

  bool _sell(int p, int s) {
    if (owner[s] != p || houses[s] == 0) return false;
    houses[s]--;
    money[p] += Biz.houseCost(s) ~/ 2;
    last = BizEvent(p)
      ..sold = true
      ..to = s;
    return true;
  }

  /// After a move is fully resolved: roll again on a double, else next player.
  void _finishMove(int p) {
    if (phase == Phase.over) return;
    if (out[p] || !_again) {
      _nextTurn();
    }
  }

  void _nextTurn() {
    _again = false;
    _doubles = 0;
    if (phase == Phase.over) return;
    var n = turn;
    do {
      n = (n + 1) % players;
      if (n == 0) {
        round++;
        if (plus) _changeNews();
      }
    } while (out[n]);
    turn = n;
    phase = Phase.roll;
    if (maxRounds > 0 && round > maxRounds) phase = Phase.over;
  }

  /// New market news every [Biz.newsEvery] rounds, for one round.
  void _changeNews() => news = round % Biz.newsEvery == 0 ? BizNews.values[math.Random(seed * 31 + round).nextInt(BizNews.values.length)] : null;

  // ------------------------------------------------------------------ bot

  /// The computer's next action ([level] 0 easy .. 2 hard).
  BizAction botAction(int level) {
    final p = turn;
    if (phase == Phase.buy) {
      final price = Biz.board[pos[p]].price;
      final reserve = const [0, 1500, 2500][level.clamp(0, 2)];
      var want = money[p] - price >= reserve;
      if (level >= 2) {
        // Completing a group is worth more cash risk.
        final b = Biz.board[pos[p]];
        if (b.kind == Sq.city && Biz.groupSquares(b.group).where((s) => s != pos[p]).every((s) => owner[s] == p)) {
          want = money[p] >= price;
        }
      }
      if (level == 0) want = money[p] >= price && (seed + _rolls) % 3 != 0;
      return want ? BizAction.buy(p) : BizAction.skip(p);
    }
    if (plus && jailTurns[p] > 0 && money[p] >= (level == 0 ? 6000 : 3000)) return BizAction.payJail(p);
    // Build before rolling when rich enough.
    if (level > 0) {
      final keep = level == 1 ? 3000 : 2000;
      final opts = buildable(p).where((s) => money[p] - buildCost(s) >= keep).toList()
        ..sort((a, b) => houses[a].compareTo(houses[b]));
      if (opts.isNotEmpty) return BizAction.build(p, opts.first);
    }
    return BizAction.roll(p);
  }
}
