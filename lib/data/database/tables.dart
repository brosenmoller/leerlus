import 'package:drift/drift.dart';

@DataClassName('Folder')
class Folders extends Table {
  TextColumn get id => text()();
  TextColumn get parentFolderId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get imagePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  // Last-write-wins timestamp for sync. Uses clientDefault because ALTER TABLE
  // ADD COLUMN forbids the expression default of withDefault.
  DateTimeColumn get updatedAt => dateTime().clientDefault(() => DateTime.now())();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('Quiz')
class Quizzes extends Table {
  TextColumn get id => text()();
  // Null = at the root.
  TextColumn get folderId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get imagePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  // Language tag of the content (e.g. 'en'). Null = language-neutral.
  TextColumn get languageCode => text().nullable()();
  // Off for quizzes that need exact answers. The default is constant, so a
  // migration can add the column with ALTER TABLE.
  BoolColumn get typoTolerance =>
      boolean().withDefault(const Constant(true))();
  // See [Folders.updatedAt].
  DateTimeColumn get updatedAt => dateTime().clientDefault(() => DateTime.now())();
  @override
  Set<Column> get primaryKey => {id};
}

class Questions extends Table {
  TextColumn get id => text()();
  TextColumn get questionText => text()();
  // JSON list of strings
  TextColumn get questionVariants => text().nullable()();
  TextColumn get answerType => text()(); // an AnswerType name
  // JSON, shaped by the answer type's config class
  TextColumn get answerConfig => text()();
  TextColumn get explanation => text().nullable()();
  TextColumn get imagePath => text().nullable()();
  // JSON list of filenames, one picked at random per showing. Null = use
  // imagePath.
  TextColumn get imagePathVariants => text().nullable()();
  // OcclusionData as JSON. Null = none.
  TextColumn get occlusionConfig => text().nullable()();
  // See [Folders.updatedAt].
  DateTimeColumn get updatedAt => dateTime().clientDefault(() => DateTime.now())();
  @override
  Set<Column> get primaryKey => {id};
}

// A question can belong to several quizzes.
class QuizQuestions extends Table {
  TextColumn get quizId => text().references(Quizzes, #id)();
  TextColumn get questionId => text().references(Questions, #id)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {quizId, questionId};
}

// A recorded deletion, so it propagates in a sync. Wins only when deletedAt is
// strictly newer than the peer's updatedAt. entityType is 'folder', 'quiz' or
// 'question'; favorites have their own tombstones in Hive.
class Tombstones extends Table {
  TextColumn get entityId => text()();
  TextColumn get entityType => text()();
  DateTimeColumn get deletedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {entityId, entityType};
}
