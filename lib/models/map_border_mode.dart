/// Whether map questions in SRS show region borders before answering.
enum MapBorderMode {
  /// Every map card shows its borders.
  always,

  /// No map card shows its borders.
  never,

  /// Learned with borders, without once in review; misses bring them back
  /// (see `SrsService.applyMapStage`).
  mixed,
}
