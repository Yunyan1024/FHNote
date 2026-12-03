/// FSRS-5 调度算法（Free Spaced Repetition Scheduler）。
///
/// 精确移植 Anki 当前采用的 FSRS-5（19 参数）。
/// 参考：https://github.com/open-spaced-repetition/awesome-fsrs 之
/// "FSRS-5" 章节（公式与默认参数）。
///
/// 记忆状态由 Stability（稳定性 S）与 Difficulty（难度 D，∈[1,10]）表示。
/// 评分 G：1=Again(重来), 2=Hard(困难), 3=Good(良好), 4=Easy(简单)。
///
/// 状态机对齐 Anki 语义：
/// - newCard：首次出现，Again 表示「还不会」（不计 lapse）。
/// - learning/relearning：学习阶段，用短间隔（learningSteps / minimumInterval）。
/// - review：复习阶段，Again 表示「忘了」（计 lapse，进入 relearning）。
library;

import 'dart:math' as math;

/// 评分（对应 FSRS 的 Grade G）。
enum Rating {
  again(1),
  hard(2),
  good(3),
  easy(4);

  const Rating(this.value);

  /// FSRS 中的 G 值（1-4）。
  final int value;
}

/// 卡片学习状态。
enum CardState { newCard, learning, review, relearning }

/// FSRS-5 参数。
class FsrsParameters {
  const FsrsParameters(this.w,
      {this.requestRetention = 0.9, this.maximumInterval = 36500});

  /// FSRS-5 官方默认参数（19 个）。
  static const List<double> defaultW = [
    0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046,
    1.54575, 0.1192, 1.01925, 1.9395, 0.11, 0.29605, 2.2698, 0.2315,
    2.9898, 0.51655, 0.6621,
  ];

  /// 参数数组（长度 19）。
  final List<double> w;

  /// 期望回忆率（默认 0.9，即 90%）。
  final double requestRetention;

  /// 最大间隔天数。
  final double maximumInterval;

  /// 使用默认参数。
  FsrsParameters.defaults()
      : this(const [
          0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046,
          1.54575, 0.1192, 1.01925, 1.9395, 0.11, 0.29605, 2.2698, 0.2315,
          2.9898, 0.51655, 0.6621,
        ]);

  double operator [](int i) => w[i];
}

/// FSRS-5 遗忘曲线参数。
/// DECAY = -0.5, FACTOR = 19/81，使得 R(S,S) = 0.9。
const double _decay = -0.5;
const double _factor = 19.0 / 81.0;

/// 可提取性 R(t, S)：距上次复习 t 天后仍记得的概率。
double retrievability(double elapsedDays, double stability) {
  return math.pow(1 + _factor * elapsedDays / stability, _decay).toDouble();
}

/// 由期望回忆率 r 反推间隔 I(r, S)。
double intervalForRetention(double retention, double stability) {
  return stability / _factor * (math.pow(retention, 1.0 / _decay) - 1.0);
}

/// 首次评分后的初始稳定性 S_0(G) = w[G-1]。
double initStability(FsrsParameters p, Rating rating) {
  return p.w[rating.value - 1];
}

/// 首次评分后的初始难度 D_0(G) = w4 - e^{w5·(G-1)} + 1。
double initDifficulty(FsrsParameters p, Rating rating) {
  final d = p.w[4] - math.exp(p.w[5] * (rating.value - 1)) + 1;
  return _clampDifficulty(d);
}

/// 难度更新（含线性阻尼与均值回归）。
///
/// ΔD = -w6·(G-3)，D' = D + ΔD·(10-D)/9，
/// 然后向 D_0(4) 均值回归：D'' = w7·D_0(4) + (1-w7)·D'。
double nextDifficulty(FsrsParameters p, double difficulty, Rating rating) {
  final deltaD = -p.w[6] * (rating.value - 3);
  final dPrime = difficulty + deltaD * (10 - difficulty) / 9;
  final d0easy = initDifficulty(p, Rating.easy);
  final dDouble = p.w[7] * d0easy + (1 - p.w[7]) * dPrime;
  return _clampDifficulty(dDouble);
}

/// 成功复习（Hard/Good/Easy）后的新稳定性。
///
/// S' = S · (e^{w8}·(11-D)·S^{-w9}·(e^{w10·(1-R)}-1)·[Hard w15]·[Easy w16] + 1)
double nextRecallStability(
  FsrsParameters p,
  double difficulty,
  double stability,
  double retrievabilityValue,
  Rating rating,
) {
  final hardPenalty = rating == Rating.hard ? p.w[15] : 1.0;
  final easyBonus = rating == Rating.easy ? p.w[16] : 1.0;
  final sInc = math.exp(p.w[8]) *
          (11 - difficulty) *
          math.pow(stability, -p.w[9]) *
          (math.exp(p.w[10] * (1 - retrievabilityValue)) - 1) *
          hardPenalty *
          easyBonus +
      1.0;
  return stability * sInc;
}

/// 遗忘（Again）后的新稳定性。
///
/// S' = w11 · D^{-w12} · ((S+1)^{w13} - 1) · e^{w14·(1-R)}
double nextForgetStability(
  FsrsParameters p,
  double difficulty,
  double stability,
  double retrievabilityValue,
) {
  return p.w[11] *
      math.pow(difficulty, -p.w[12]) *
      (math.pow(stability + 1, p.w[13]) - 1) *
      math.exp(p.w[14] * (1 - retrievabilityValue));
}

/// 同日复习（FSRS-5 新增）：S' = S · e^{w17·(G-3+w18)}。
double sameDayStability(FsrsParameters p, double stability, Rating rating) {
  return stability * math.exp(p.w[17] * (rating.value - 3 + p.w[18]));
}

double _clampDifficulty(double d) => d.clamp(1.0, 10.0);

/// 一张闪卡的记忆状态。
class FsrsCard {
  FsrsCard({
    required this.id,
    this.state = CardState.newCard,
    this.stability = 0,
    this.difficulty = 0,
    this.due,
    this.lastReview,
    this.elapsedDays = 0,
    this.scheduledDays = 0,
    this.reps = 0,
    this.lapses = 0,
    this.learningSteps = const [],
    this.stepIndex = 0,
  });

  final String id;
  CardState state;

  /// 稳定性 S。
  double stability;

  /// 难度 D ∈ [1,10]。
  double difficulty;

  /// 到期时间。
  DateTime? due;

  /// 上次复习时间。
  DateTime? lastReview;

  /// 距上次复习经过的天数。
  double elapsedDays;

  /// 本次调度安排的天数。
  double scheduledDays;

  /// 复习次数（进入 review 的次数）。
  int reps;

  /// 遗忘次数（review 阶段按 Again 的次数）。
  int lapses;

  /// 学习阶段步骤（天数），空表示「通过即毕业」。
  List<double> learningSteps;

  /// 当前学习步骤索引。
  int stepIndex;

  FsrsCard copy() => FsrsCard(
        id: id,
        state: state,
        stability: stability,
        difficulty: difficulty,
        due: due,
        lastReview: lastReview,
        elapsedDays: elapsedDays,
        scheduledDays: scheduledDays,
        reps: reps,
        lapses: lapses,
        learningSteps: learningSteps,
        stepIndex: stepIndex,
      );
}

/// 一次复习记录。
class ReviewLog {
  ReviewLog({
    required this.card,
    required this.rating,
    required this.elapsedDays,
    required this.scheduledDays,
    required this.state,
  });

  final FsrsCard card;
  final Rating rating;
  final double elapsedDays;
  final double scheduledDays;
  final CardState state;
}

/// FSRS-5 调度器。
class FsrsScheduler {
  FsrsScheduler({
    FsrsParameters? parameters,
    this.minimumInterval = 0.5,
  }) : parameters = parameters ?? FsrsParameters.defaults();

  final FsrsParameters parameters;

  /// 学习阶段的最小重试间隔（天）。当卡片进入 learning/relearning
  /// 且无学习步骤时使用。
  final double minimumInterval;

  /// 对一张卡执行一次复习，返回更新后的卡与复习记录。
  ReviewLog review(FsrsCard card, Rating rating, {DateTime? now}) {
    final reviewTime = now ?? DateTime.now();
    final c = card.copy();

    switch (c.state) {
      case CardState.newCard:
        return _reviewNew(c, rating, reviewTime);
      case CardState.learning:
      case CardState.relearning:
        return _reviewLearning(c, rating, reviewTime);
      case CardState.review:
        return _reviewReview(c, rating, reviewTime);
    }
  }

  ReviewLog _reviewNew(FsrsCard card, Rating rating, DateTime now) {
    final c = card.copy();
    c.lastReview = now;
    c.elapsedDays = 0;
    c.stability = initStability(parameters, rating);
    c.difficulty = initDifficulty(parameters, rating);
    c.stepIndex = 0;

    if (rating == Rating.again) {
      // 还不会：进入 learning，短间隔重试，不计 lapse
      c.state = CardState.learning;
      c.scheduledDays = _firstLearningInterval(c);
      c.due = now.add(_days(c.scheduledDays));
      return _log(c, rating, 0, c.scheduledDays);
    }

    // 首次通过
    if (c.learningSteps.isNotEmpty) {
      c.state = CardState.learning;
      c.scheduledDays = c.learningSteps[0];
      c.due = now.add(_days(c.scheduledDays));
      return _log(c, rating, 0, c.scheduledDays);
    }

    // 无学习步骤：直接毕业
    return _graduate(c, rating, now);
  }

  ReviewLog _reviewLearning(FsrsCard card, Rating rating, DateTime now) {
    final c = card.copy();
    final elapsed = c.lastReview == null
        ? 0.0
        : now.difference(c.lastReview!).inMinutes / (24 * 60);
    c.elapsedDays = elapsed;
    c.lastReview = now;

    if (rating == Rating.again) {
      // 学习阶段遗忘：回到第一步，不计 lapse（还在学）
      c.state = CardState.relearning;
      c.stepIndex = 0;
      final r = c.stability > 0 ? retrievability(elapsed, c.stability) : 0.9;
      c.stability = nextForgetStability(parameters, c.difficulty, c.stability, r);
      c.scheduledDays = _firstLearningInterval(c);
      c.due = now.add(_days(c.scheduledDays));
      return _log(c, rating, elapsed, c.scheduledDays);
    }

    // 推进学习步骤或毕业
    if (c.learningSteps.isNotEmpty && c.stepIndex < c.learningSteps.length - 1) {
      c.stepIndex++;
      c.scheduledDays = c.learningSteps[c.stepIndex];
      c.due = now.add(_days(c.scheduledDays));
      return _log(c, rating, elapsed, c.scheduledDays);
    }

    return _graduate(c, rating, now);
  }

  ReviewLog _graduate(FsrsCard card, Rating rating, DateTime now) {
    final c = card.copy();
    c.state = CardState.review;
    c.reps++;
    c.lastReview = now;
    c.elapsedDays = 0;
    c.stepIndex = 0;
    c.scheduledDays = _nextInterval(c.stability, rating);
    c.scheduledDays = c.scheduledDays.clamp(0.0, parameters.maximumInterval);
    c.due = now.add(_days(c.scheduledDays));
    return _log(c, rating, 0, c.scheduledDays);
  }

  ReviewLog _reviewReview(FsrsCard card, Rating rating, DateTime now) {
    final c = card.copy();
    final elapsed = c.lastReview == null
        ? 0.0
        : now.difference(c.lastReview!).inMinutes / (24 * 60);
    c.elapsedDays = elapsed;
    c.lastReview = now;
    c.reps++;

    final r = retrievability(elapsed, c.stability);

    if (rating == Rating.again) {
      // 忘了：计 lapse，进入 relearning
      c.lapses++;
      c.state = CardState.relearning;
      c.stepIndex = 0;
      final newS = nextForgetStability(parameters, c.difficulty, c.stability, r);
      c.stability = newS;
      c.difficulty = nextDifficulty(parameters, c.difficulty, rating);
      c.scheduledDays = _firstLearningInterval(c);
      c.due = now.add(_days(c.scheduledDays));
      return _log(c, rating, elapsed, c.scheduledDays);
    }

    // 成功
    final newS =
        nextRecallStability(parameters, c.difficulty, c.stability, r, rating);
    final newD = nextDifficulty(parameters, c.difficulty, rating);
    c.stability = newS;
    c.difficulty = newD;
    c.scheduledDays = _nextInterval(newS, rating);
    c.scheduledDays = c.scheduledDays.clamp(0.0, parameters.maximumInterval);
    c.due = now.add(_days(c.scheduledDays));
    return _log(c, rating, elapsed, c.scheduledDays);
  }

  double _firstLearningInterval(FsrsCard card) {
    return card.learningSteps.isNotEmpty ? card.learningSteps[0] : minimumInterval;
  }

  /// 由稳定性计算下一次间隔（考虑 hard 折扣 / easy 加成）。
  double _nextInterval(double stability, Rating rating) {
    var interval = intervalForRetention(parameters.requestRetention, stability);
    if (rating == Rating.hard) {
      interval = interval / 1.2;
    } else if (rating == Rating.easy) {
      interval = interval * 1.3;
    }
    return interval;
  }

  ReviewLog _log(
    FsrsCard card,
    Rating rating,
    double elapsed,
    double scheduled,
  ) {
    return ReviewLog(
      card: card,
      rating: rating,
      elapsedDays: elapsed,
      scheduledDays: scheduled,
      state: card.state,
    );
  }

  Duration _days(double d) =>
      Duration(milliseconds: (d * 24 * 60 * 60 * 1000).round());
}
