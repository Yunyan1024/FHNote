package com.notecode.util;

/**
 * FSRS-5 调度算法（逐行移植自 core/lib/src/fsrs/fsrs.dart）。
 *
 * 参数与公式与 Flutter 版完全一致，保证两个版本对同一张卡的调度结果相同。
 * 纯 JDK，无 android 依赖，可单测。
 */
public final class Fsrs {
    public static final int AGAIN = 1;
    public static final int HARD = 2;
    public static final int GOOD = 3;
    public static final int EASY = 4;

    public static final int STATE_NEW = 0;
    public static final int STATE_LEARNING = 1;
    public static final int STATE_REVIEW = 2;
    public static final int STATE_RELEARNING = 3;

    /** FSRS-5 官方默认 19 参数。 */
    public static final double[] W = {
            0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046,
            1.54575, 0.1192, 1.01925, 1.9395, 0.11, 0.29605, 2.2698, 0.2315,
            2.9898, 0.51655, 0.6621,
    };

    private static final double DECAY = -0.5;
    private static final double FACTOR = 19.0 / 81.0;
    private static final long DAY_MS = 24L * 60 * 60 * 1000;
    private static final double RETENTION = 0.9;

    /** 期望回忆率（复习参数，设置里可调；默认 0.9）。 */
    public static double desiredRetention = RETENTION;
    private static final double MAX_INTERVAL = 36500;
    private static final double MIN_INTERVAL = 0.5;

    private Fsrs() {}

    /** 一张闪卡的记忆状态（due / lastReview 用毫秒时间戳，便于 JSON 存储）。 */
    public static final class Card {
        public String id;
        public int state = STATE_NEW;
        public double stability;
        public double difficulty;
        public long due;
        public long lastReview;
        public boolean hasLastReview;
        public double elapsedDays;
        public double scheduledDays;
        public int reps;
        public int lapses;
        public double[] learningSteps = new double[0];
        public int stepIndex;

        public Card(String id) {
            this.id = id;
        }

        public Card copy() {
            Card c = new Card(id);
            c.state = state;
            c.stability = stability;
            c.difficulty = difficulty;
            c.due = due;
            c.lastReview = lastReview;
            c.hasLastReview = hasLastReview;
            c.elapsedDays = elapsedDays;
            c.scheduledDays = scheduledDays;
            c.reps = reps;
            c.lapses = lapses;
            c.learningSteps = learningSteps.clone();
            c.stepIndex = stepIndex;
            return c;
        }

        public boolean isDue(long now) {
            return due <= now;
        }
    }

    // ── 公式 ─────────────────────────────────────
    public static double retrievability(double elapsedDays, double stability) {
        return Math.pow(1 + FACTOR * elapsedDays / stability, DECAY);
    }

    public static double intervalForRetention(double retention, double stability) {
        return stability / FACTOR * (Math.pow(retention, 1.0 / DECAY) - 1.0);
    }

    public static double initStability(int rating) {
        return W[rating - 1];
    }

    public static double initDifficulty(int rating) {
        double d = W[4] - Math.exp(W[5] * (rating - 1)) + 1;
        return clampDifficulty(d);
    }

    public static double nextDifficulty(double difficulty, int rating) {
        double deltaD = -W[6] * (rating - 3);
        double dPrime = difficulty + deltaD * (10 - difficulty) / 9;
        double d0Easy = initDifficulty(EASY);
        return clampDifficulty(W[7] * d0Easy + (1 - W[7]) * dPrime);
    }

    public static double nextRecallStability(double difficulty, double stability,
                                             double r, int rating) {
        double hardPenalty = rating == HARD ? W[15] : 1.0;
        double easyBonus = rating == EASY ? W[16] : 1.0;
        double sInc = Math.exp(W[8]) * (11 - difficulty)
                * Math.pow(stability, -W[9])
                * (Math.exp(W[10] * (1 - r)) - 1)
                * hardPenalty * easyBonus + 1.0;
        return stability * sInc;
    }

    public static double nextForgetStability(double difficulty, double stability, double r) {
        return W[11] * Math.pow(difficulty, -W[12])
                * (Math.pow(stability + 1, W[13]) - 1)
                * Math.exp(W[14] * (1 - r));
    }

    public static double sameDayStability(double stability, int rating) {
        return stability * Math.exp(W[17] * (rating - 3 + W[18]));
    }

    private static double clampDifficulty(double d) {
        return Math.max(1.0, Math.min(10.0, d));
    }

    // ── 调度 ─────────────────────────────────────
    /** 对一张卡执行一次复习，返回更新后的卡（不改原对象）。 */
    public static Card review(Card card, int rating, long now) {
        Card c = card.copy();
        if (c.state == STATE_NEW) return reviewNew(c, rating, now);
        if (c.state == STATE_LEARNING || c.state == STATE_RELEARNING) {
            return reviewLearning(c, rating, now);
        }
        return reviewReview(c, rating, now);
    }

    private static Card reviewNew(Card c, int rating, long now) {
        c.lastReview = now;
        c.hasLastReview = true;
        c.elapsedDays = 0;
        c.stability = initStability(rating);
        c.difficulty = initDifficulty(rating);
        c.stepIndex = 0;
        if (rating == AGAIN) {
            c.state = STATE_LEARNING;
            c.scheduledDays = firstLearningInterval(c);
            c.due = now + days(c.scheduledDays);
            return c;
        }
        if (c.learningSteps.length > 0) {
            c.state = STATE_LEARNING;
            c.scheduledDays = c.learningSteps[0];
            c.due = now + days(c.scheduledDays);
            return c;
        }
        return graduate(c, rating, now);
    }

    private static Card reviewLearning(Card c, int rating, long now) {
        double elapsed = c.hasLastReview ? (now - c.lastReview) / (double) DAY_MS : 0;
        c.elapsedDays = elapsed;
        c.lastReview = now;
        c.hasLastReview = true;
        if (rating == AGAIN) {
            c.state = STATE_RELEARNING;
            c.stepIndex = 0;
            double r = c.stability > 0 ? retrievability(elapsed, c.stability) : 0.9;
            c.stability = nextForgetStability(c.difficulty, c.stability, r);
            c.scheduledDays = firstLearningInterval(c);
            c.due = now + days(c.scheduledDays);
            return c;
        }
        if (c.learningSteps.length > 0 && c.stepIndex < c.learningSteps.length - 1) {
            c.stepIndex++;
            c.scheduledDays = c.learningSteps[c.stepIndex];
            c.due = now + days(c.scheduledDays);
            return c;
        }
        return graduate(c, rating, now);
    }

    private static Card graduate(Card c, int rating, long now) {
        c.state = STATE_REVIEW;
        c.reps++;
        c.lastReview = now;
        c.hasLastReview = true;
        c.elapsedDays = 0;
        c.stepIndex = 0;
        c.scheduledDays = clampInterval(nextInterval(c.stability, rating));
        c.due = now + days(c.scheduledDays);
        return c;
    }

    private static Card reviewReview(Card c, int rating, long now) {
        double elapsed = c.hasLastReview ? (now - c.lastReview) / (double) DAY_MS : 0;
        c.elapsedDays = elapsed;
        c.lastReview = now;
        c.hasLastReview = true;
        c.reps++;
        double r = retrievability(elapsed, c.stability);
        if (rating == AGAIN) {
            c.lapses++;
            c.state = STATE_RELEARNING;
            c.stepIndex = 0;
            c.stability = nextForgetStability(c.difficulty, c.stability, r);
            c.difficulty = nextDifficulty(c.difficulty, rating);
            c.scheduledDays = firstLearningInterval(c);
            c.due = now + days(c.scheduledDays);
            return c;
        }
        double newS = nextRecallStability(c.difficulty, c.stability, r, rating);
        c.difficulty = nextDifficulty(c.difficulty, rating);
        c.stability = newS;
        c.scheduledDays = clampInterval(nextInterval(newS, rating));
        c.due = now + days(c.scheduledDays);
        return c;
    }

    private static double firstLearningInterval(Card c) {
        return c.learningSteps.length > 0 ? c.learningSteps[0] : MIN_INTERVAL;
    }

    private static double nextInterval(double stability, int rating) {
        double interval = intervalForRetention(desiredRetention, stability);
        if (rating == HARD) interval = interval / 1.2;
        else if (rating == EASY) interval = interval * 1.3;
        return interval;
    }

    private static double clampInterval(double days) {
        return Math.max(0, Math.min(MAX_INTERVAL, days));
    }

    private static long days(double d) {
        return Math.round(d * DAY_MS);
    }
}
