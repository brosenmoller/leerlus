/// How much celebration the app shows while studying. Ordered: each level
/// adds to the one before it. Shown to the user by name only.
enum EffectsLevel {
  /// No decorative motion; functional motion (page transitions, the map
  /// flying to an answer) jumps instead.
  off,

  /// Confetti on a correct answer, transitions, the progress bar sliding.
  subtle,

  /// Adds the combo meter and the end-of-session highlights.
  lively,

  /// Adds lightning at combo milestones, encouraging messages, count-ups and
  /// haptics.
  full;

  bool atLeast(EffectsLevel other) => index >= other.index;
}
