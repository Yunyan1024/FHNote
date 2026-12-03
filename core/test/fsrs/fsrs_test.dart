import 'package:notecode_core/src/fsrs/fsrs.dart';
import 'package:test/test.dart';

void main() {
  final p = FsrsParameters.defaults();

  group('FSRS 遗忘曲线与间隔', () {
    test('R(S, S) = 0.9（间隔等于稳定性时回忆率 90%）', () {
      final r = retrievability(10, 10);
      expect(r, closeTo(0.9, 1e-9));
    });

    test('R 随时间单调递减', () {
      final r0 = retrievability(0, 10);
      final r1 = retrievability(1, 10);
      final r10 = retrievability(10, 10);
      expect(r0, closeTo(1.0, 1e-9));
      expect(r1, lessThan(r0));
      expect(r10, lessThan(r1));
      expect(r10, closeTo(0.9, 1e-9));
    });

    test('I(0.9, S) = S', () {
      expect(intervalForRetention(0.9, 10), closeTo(10, 1e-9));
    });

    test('I 随期望回忆率提高而减小', () {
      final iLow = intervalForRetention(0.8, 10);
      final iHigh = intervalForRetention(0.95, 10);
      expect(iHigh, lessThan(iLow));
    });
  });

  group('初始稳定性与难度', () {
    test('S_0(G) = w[G-1]', () {
      expect(initStability(p, Rating.again), closeTo(p.w[0], 1e-12));
      expect(initStability(p, Rating.hard), closeTo(p.w[1], 1e-12));
      expect(initStability(p, Rating.good), closeTo(p.w[2], 1e-12));
      expect(initStability(p, Rating.easy), closeTo(p.w[3], 1e-12));
    });

    test('D_0(1) = w4（Again 初始难度）', () {
      expect(initDifficulty(p, Rating.again), closeTo(p.w[4], 1e-9));
    });

    test('D_0 随评分升高而降低（易卡难度低）', () {
      final dAgain = initDifficulty(p, Rating.again);
      final dGood = initDifficulty(p, Rating.good);
      final dEasy = initDifficulty(p, Rating.easy);
      expect(dGood, lessThan(dAgain));
      expect(dEasy, lessThan(dGood));
    });

    test('D_0 始终在 [1,10] 内', () {
      for (final r in Rating.values) {
        final d = initDifficulty(p, r);
        expect(d, greaterThanOrEqualTo(1.0));
        expect(d, lessThanOrEqualTo(10.0));
      }
    });
  });

  group('难度更新', () {
    test('Good 评分难度基本不变（均值回归方向）', () {
      final d = nextDifficulty(p, 5.0, Rating.good);
      expect(d, closeTo(5.0, 1.0)); // 大致在 5 附近
    });

    test('Easy 降低难度，Again 提高难度', () {
      final base = 5.0;
      final dEasy = nextDifficulty(p, base, Rating.easy);
      final dAgain = nextDifficulty(p, base, Rating.again);
      expect(dEasy, lessThan(base));
      expect(dAgain, greaterThan(base));
    });

    test('难度始终 clamp 在 [1,10]', () {
      for (final r in Rating.values) {
        final d = nextDifficulty(p, 1.0, r);
        expect(d, greaterThanOrEqualTo(1.0));
        expect(d, lessThanOrEqualTo(10.0));
        final d2 = nextDifficulty(p, 10.0, r);
        expect(d2, greaterThanOrEqualTo(1.0));
        expect(d2, lessThanOrEqualTo(10.0));
      }
    });
  });

  group('稳定性更新', () {
    test('成功复习稳定性增加（SInc >= 1）', () {
      final s = nextRecallStability(p, 5.0, 10.0, 0.9, Rating.good);
      expect(s, greaterThan(10.0));
    });

    test('困难卡（高 D）稳定性增幅小于简单卡（低 D）', () {
      final sHard = nextRecallStability(p, 8.0, 10.0, 0.9, Rating.good);
      final sEasy = nextRecallStability(p, 2.0, 10.0, 0.9, Rating.good);
      expect(sHard, lessThan(sEasy));
    });

    test('低 R 时稳定性增幅更大（间隔效应）', () {
      final sHighR = nextRecallStability(p, 5.0, 10.0, 0.95, Rating.good);
      final sLowR = nextRecallStability(p, 5.0, 10.0, 0.7, Rating.good);
      expect(sLowR, greaterThan(sHighR));
    });

    test('Hard 折扣使稳定性小于 Good', () {
      final sHard = nextRecallStability(p, 5.0, 10.0, 0.9, Rating.hard);
      final sGood = nextRecallStability(p, 5.0, 10.0, 0.9, Rating.good);
      expect(sHard, lessThan(sGood));
    });

    test('Easy 加成使稳定性大于 Good', () {
      final sEasy = nextRecallStability(p, 5.0, 10.0, 0.9, Rating.easy);
      final sGood = nextRecallStability(p, 5.0, 10.0, 0.9, Rating.good);
      expect(sEasy, greaterThan(sGood));
    });

    test('遗忘后稳定性显著下降', () {
      final s = nextForgetStability(p, 5.0, 100.0, 0.9);
      expect(s, lessThan(100.0));
    });

    test('遗忘后稳定性不可能高于原稳定性', () {
      for (final stability in [1.0, 5.0, 20.0, 100.0]) {
        final s = nextForgetStability(p, 5.0, stability, 0.9);
        expect(s, lessThanOrEqualTo(stability));
      }
    });
  });

  group('调度器 - 状态机', () {
    final scheduler = FsrsScheduler();

    test('新卡首次 Good → 毕业进入 review', () {
      final card = FsrsCard(id: 'c1', state: CardState.newCard);
      final log = scheduler.review(card, Rating.good);
      expect(log.state, CardState.review);
      expect(log.card.stability, greaterThan(0));
      expect(log.card.difficulty, greaterThanOrEqualTo(1));
      expect(log.card.reps, 1);
      expect(log.card.lapses, 0);
    });

    test('新卡首次 Again → 仍在 learning，不计 lapse（还不会）', () {
      final card = FsrsCard(id: 'c2', state: CardState.newCard);
      final log = scheduler.review(card, Rating.again);
      expect(log.state, CardState.learning);
      expect(log.card.stability, greaterThan(0));
      expect(log.card.lapses, 0);
    });

    test('review 卡 Good → 间隔增加，状态保持 review', () {
      final card = FsrsCard(
        id: 'c3',
        state: CardState.review,
        stability: 10,
        difficulty: 5,
        lastReview: DateTime.now().subtract(const Duration(days: 10)),
      );
      final log = scheduler.review(card, Rating.good);
      expect(log.state, CardState.review);
      expect(log.card.scheduledDays, greaterThan(0));
    });

    test('review 卡 Again → 进入 relearning，lapses+1，稳定性下降', () {
      final card = FsrsCard(
        id: 'c4',
        state: CardState.review,
        stability: 50,
        difficulty: 5,
        lastReview: DateTime.now().subtract(const Duration(days: 30)),
      );
      final log = scheduler.review(card, Rating.again);
      expect(log.state, CardState.relearning);
      expect(log.card.lapses, 1);
      expect(log.card.stability, lessThan(50));
    });

    test('到期时间被正确设置', () {
      final now = DateTime(2026, 1, 1, 12);
      final card = FsrsCard(id: 'c5', state: CardState.newCard);
      final log = scheduler.review(card, Rating.good, now: now);
      expect(log.card.due, isNotNull);
      expect(log.card.due!.isAfter(now), true);
    });

    test('调度不修改原始卡对象', () {
      final card = FsrsCard(
        id: 'c6',
        state: CardState.review,
        stability: 10,
        difficulty: 5,
        lastReview: DateTime.now().subtract(const Duration(days: 5)),
      );
      final before = card.stability;
      scheduler.review(card, Rating.good);
      expect(card.stability, before);
    });
  });

  group('调度器 - 确定性', () {
    test('相同输入产生相同输出', () {
      final s = FsrsScheduler();
      FsrsCard mkCard() => FsrsCard(
            id: 'x',
            state: CardState.review,
            stability: 12.5,
            difficulty: 4.2,
            lastReview: DateTime(2026, 1, 1),
          );
      final now = DateTime(2026, 1, 20);
      final a = s.review(mkCard(), Rating.good, now: now);
      final b = s.review(mkCard(), Rating.good, now: now);
      expect(a.card.scheduledDays, b.card.scheduledDays);
      expect(a.card.stability, b.card.stability);
      expect(a.card.difficulty, b.card.difficulty);
    });
  });
}
