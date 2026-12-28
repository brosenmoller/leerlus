enum AnswerType {
  multipleChoice,
  typed,
  imageClick,
  flashcard,
  sorting,
  set,
  external,
  mapRegion,
}

extension AnswerTypeJson on AnswerType {
  /// Key of the answer config in export/import JSON. An exhaustive switch, so a
  /// new type does not compile until its key is added.
  String get configJsonKey => switch (this) {
        AnswerType.multipleChoice => 'multipleChoiceConfig',
        AnswerType.typed => 'typedAnswerConfig',
        AnswerType.imageClick => 'imageClickConfig',
        AnswerType.flashcard => 'flashcardConfig',
        AnswerType.sorting => 'sortingConfig',
        AnswerType.set => 'setConfig',
        AnswerType.external => 'externalConfig',
        AnswerType.mapRegion => 'mapRegionConfig',
      };
}

/// Null for an unknown type (data from a newer version).
AnswerType? answerTypeFromName(String name) {
  for (final type in AnswerType.values) {
    if (type.name == name) return type;
  }
  return null;
}
