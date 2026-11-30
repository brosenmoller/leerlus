class SrsSettings {
  static const double defaultLapseMultiplier = 0.25;
  static const double defaultEaseAgain = -0.20;
  static const double defaultEaseHard = -0.15;
  static const double defaultEaseGood = 0.0;
  static const double defaultEaseEasy = 0.15;
  static const double defaultInitialEase = 2.0;
  static const int defaultMaxIntervalDays = 365;
  static const double defaultHardMultiplier = 0.5;
  static const double defaultEasyBonus = 1.3;
  static const int defaultHardStartMinutes = 30;
  static const int defaultGoodStartDays = 1;
  static const int defaultEasyStartDays = 3;

  final double lapseMultiplier;
  final double easeAgain;
  final double easeHard;
  final double easeGood;
  final double easeEasy;
  final double initialEase;
  final int maxIntervalDays;

  /// On "Hard" a reviewed card's interval is multiplied by this, so Hard
  /// brings the card back sooner than last time.
  final double hardMultiplier;

  /// Extra multiplier on top of the ease factor for "Easy".
  final double easyBonus;

  /// Each start value is both the interval a new card gets for that button and
  /// the floor for that button on later reviews.
  final int hardStartMinutes;
  final int goodStartDays;
  final int easyStartDays;

  const SrsSettings({
    this.lapseMultiplier = defaultLapseMultiplier,
    this.easeAgain = defaultEaseAgain,
    this.easeHard = defaultEaseHard,
    this.easeGood = defaultEaseGood,
    this.easeEasy = defaultEaseEasy,
    this.initialEase = defaultInitialEase,
    this.maxIntervalDays = defaultMaxIntervalDays,
    this.hardMultiplier = defaultHardMultiplier,
    this.easyBonus = defaultEasyBonus,
    this.hardStartMinutes = defaultHardStartMinutes,
    this.goodStartDays = defaultGoodStartDays,
    this.easyStartDays = defaultEasyStartDays,
  });

  SrsSettings copyWith({
    double? lapseMultiplier,
    double? easeAgain,
    double? easeHard,
    double? easeGood,
    double? easeEasy,
    double? initialEase,
    int? maxIntervalDays,
    double? hardMultiplier,
    double? easyBonus,
    int? hardStartMinutes,
    int? goodStartDays,
    int? easyStartDays,
  }) {
    return SrsSettings(
      lapseMultiplier: lapseMultiplier ?? this.lapseMultiplier,
      easeAgain: easeAgain ?? this.easeAgain,
      easeHard: easeHard ?? this.easeHard,
      easeGood: easeGood ?? this.easeGood,
      easeEasy: easeEasy ?? this.easeEasy,
      initialEase: initialEase ?? this.initialEase,
      maxIntervalDays: maxIntervalDays ?? this.maxIntervalDays,
      hardMultiplier: hardMultiplier ?? this.hardMultiplier,
      easyBonus: easyBonus ?? this.easyBonus,
      hardStartMinutes: hardStartMinutes ?? this.hardStartMinutes,
      goodStartDays: goodStartDays ?? this.goodStartDays,
      easyStartDays: easyStartDays ?? this.easyStartDays,
    );
  }
}
