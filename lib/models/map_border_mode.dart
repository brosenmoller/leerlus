/// Whether SRS map questions show region borders before answering.
enum MapBorderMode {
  always,

  never,

  /// With borders while learning, without in review (see
  /// `SrsService.applyMapStage`).
  mixed,
}
