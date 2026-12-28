/// How much celebration the app shows. Each level includes the ones before it.
enum EffectsLevel {
  /// Functional motion (page transitions, the map flying to an answer) jumps.
  off,

  /// Confetti, transitions, progress bar slide.
  subtle,

  /// + combo meter, end-of-session highlights.
  lively,

  /// + lightning, encouraging messages, count-ups, haptics.
  full;

  bool atLeast(EffectsLevel other) => index >= other.index;
}
