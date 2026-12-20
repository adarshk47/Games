import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/games/business/logic/business_logic.dart';

BusinessGame _bots(int n, int seed, {int rounds = 30, int level = 1, int cap = 20000}) {
  final g = BusinessGame(players: n, seed: seed, maxRounds: rounds, plus: true);
  for (var i = 0; i < cap && g.phase != Phase.over; i++) {
    expect(g.apply(g.botAction(level)), isTrue);
  }
  return g;
}

void main() {
  test('plus games end, money stays positive, the new rules all come up', () {
    final cards = <int>{};
    final news = <BizNews>{};
    var jackpots = 0, jailFees = 0;
    for (var seed = 0; seed < 60; seed++) {
      final g = BusinessGame(players: 2 + seed % 3, seed: seed, maxRounds: 30, plus: true);
      for (var i = 0; i < 20000 && g.phase != Phase.over; i++) {
        final before = [for (var p = 0; p < g.players; p++) g.money[p]];
        expect(g.apply(g.botAction(seed % 3)), isTrue);
        if (g.last.card != null) cards.add(g.last.card!);
        if (g.news != null) news.add(g.news!);
        if (g.last.jackpot != null) jackpots++;
        if (g.last.jailPaid) jailFees++;
        expect(before.length, g.players);
        expect(g.money.every((m) => m >= 0), isTrue);
        expect(g.pot, greaterThanOrEqualTo(0));
      }
      expect(g.phase, Phase.over, reason: 'seed $seed');
    }
    expect(cards.length, 30, reason: 'every card was drawn');
    expect(news.length, BizNews.values.length);
    expect(jackpots, greaterThan(10));
    expect(jailFees, greaterThan(5));
  });

  test('games until one is left still finish', () {
    for (var seed = 0; seed < 6; seed++) {
      expect(_bots(2, seed, rounds: 0, level: 2, cap: 40000).phase, Phase.over);
    }
  });

  test('online games keep the classic rules', () {
    final g = BusinessGame(players: 2, seed: 4, maxRounds: 40);
    for (var i = 0; i < 4000 && g.phase != Phase.over; i++) {
      g.apply(g.botAction(1));
      expect(g.pot, 0);
      expect(g.news, isNull);
      if (g.last.card case final c?) expect(c % 100, lessThan(10));
    }
    g.jailTurns[g.turn] = 1;
    expect(g.apply(BizAction.payJail(g.turn)), isFalse);
    expect(g.dealable(0), isEmpty);
  });

  test('deals: price rises when it completes a group; not once built on', () {
    final g = BusinessGame(players: 2, seed: 1, plus: true);
    final grp = Biz.groupSquares(3);
    for (final s in grp) {
      g.owner[s] = 0;
    }
    g.owner[grp.first] = 1;
    final price = Biz.board[grp.first].price;
    expect(g.askingPrice(grp.first, 0), price * 25 ~/ 10);
    expect(g.deal(0, grp.first, price * 25 ~/ 10), isTrue);
    expect(g.ownsGroup(0, 3), isTrue);
    expect(g.money[0] + g.money[1], Biz.startMoney * 2, reason: 'money only changes hands');
    g.houses[grp.first] = 1;
    g.turn = 1;
    expect(g.dealable(1), isNot(contains(grp.last)));
  });

  test('news: festival doubles rent, sale halves houses, strike frees transport', () {
    final g = BusinessGame(players: 2, seed: 1, plus: true);
    final city = Biz.groupSquares(2).first;
    g.owner[city] = 1;
    g.owner[5] = 1;
    final rent = g.rent(city, 7), train = g.rent(5, 7);
    g.news = BizNews.festival;
    expect(g.rent(city, 7), rent * 2);
    g.news = BizNews.strike;
    expect(g.rent(5, 7), 0);
    expect(train, greaterThan(0));
    g.news = BizNews.sale;
    expect(g.buildCost(city), Biz.houseCost(city) ~/ 2);
  });
}
