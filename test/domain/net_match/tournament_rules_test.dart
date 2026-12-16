import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/domain/net_match/net_draw.dart';
import 'package:quizzy/domain/pool/question_pool.dart';
import 'package:quizzy/features/multiplayer/multiplayer_controller.dart';
import 'package:quizzy/data/models/question.dart';

PoolCategory _category(String id) => PoolCategory(
  id: id,
  name: id,
  icon: '',
  questions: [
    Question(id: '$id-1', text: 'Frage', answers: const ['a', 'b']),
  ],
);

void main() {
  group('NetDraw.roundOptions', () {
    test('gives every round distinct categories while the pool allows it', () {
      final playable = [for (var i = 0; i < 12; i++) _category('c$i')];
      final rounds = NetDraw.roundOptions(
        playable: playable,
        rounds: 3,
        count: 4,
        random: Random(7),
      );
      expect(rounds, hasLength(3));
      final all = rounds.expand((r) => r).toList();
      expect(all.toSet(), hasLength(12));
      for (final round in rounds) {
        expect(round, hasLength(4));
      }
    });

    test('repeats categories only when the pool is too small', () {
      final playable = [for (var i = 0; i < 5; i++) _category('c$i')];
      final rounds = NetDraw.roundOptions(
        playable: playable,
        rounds: 3,
        count: 4,
        random: Random(1),
      );
      for (final round in rounds) {
        expect(round, hasLength(4));
        expect(round.toSet(), hasLength(4), reason: 'no duplicate in a round');
      }
    });
  });

  group('NetRule', () {
    test('parses known names and falls back to classic', () {
      expect(NetRule.parse('tournament'), NetRule.tournament);
      expect(NetRule.parse('team'), NetRule.team);
      expect(NetRule.parse(null), NetRule.classic);
      expect(NetRule.parse('unknown'), NetRule.classic);
    });

    test('tournament has three rounds, the others one', () {
      expect(NetRule.tournament.rounds, 3);
      expect(NetRule.classic.rounds, 1);
      expect(NetRule.team.rounds, 1);
    });

    test('team needs exactly two seats', () {
      expect(NetRule.team.minSeats(NetMode.party), 2);
      expect(NetRule.team.maxSeats(NetMode.party), 2);
      expect(NetRule.tournament.minSeats(NetMode.party), 3);
      expect(NetRule.tournament.maxSeats(NetMode.party), 8);
    });
  });
}
