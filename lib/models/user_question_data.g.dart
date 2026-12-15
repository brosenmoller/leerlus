// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_question_data.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UserQuestionDataAdapter extends TypeAdapter<UserQuestionData> {
  @override
  final int typeId = 0;

  @override
  UserQuestionData read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UserQuestionData(
      questionId: fields[0] as String,
      streak: fields[1] as int,
      easeFactor: fields[2] as double,
      intervalSeconds: fields[3] as double,
      spacedRepetitionEnabled: fields[6] as bool,
      enrollmentChangedAt: fields[7] as DateTime?,
      queued: fields[8] == null ? false : fields[8] as bool,
      stability: fields[9] as double?,
      difficulty: fields[10] as double?,
      fsrsState: fields[11] as int?,
      fsrsStep: fields[12] as int?,
      mapStage: fields[13] == null ? 0 : fields[13] as int,
      mapStageMisses: fields[14] == null ? 0 : fields[14] as int,
      lapses: fields[15] == null ? 0 : fields[15] as int,
      suspended: fields[16] == null ? false : fields[16] as bool,
      suspendedChangedAt: fields[17] as DateTime?,
      lastReviewed: fields[4] as DateTime?,
      nextReview: fields[5] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, UserQuestionData obj) {
    writer
      ..writeByte(18)
      ..writeByte(0)
      ..write(obj.questionId)
      ..writeByte(1)
      ..write(obj.streak)
      ..writeByte(2)
      ..write(obj.easeFactor)
      ..writeByte(3)
      ..write(obj.intervalSeconds)
      ..writeByte(4)
      ..write(obj.lastReviewed)
      ..writeByte(5)
      ..write(obj.nextReview)
      ..writeByte(6)
      ..write(obj.spacedRepetitionEnabled)
      ..writeByte(7)
      ..write(obj.enrollmentChangedAt)
      ..writeByte(8)
      ..write(obj.queued)
      ..writeByte(9)
      ..write(obj.stability)
      ..writeByte(10)
      ..write(obj.difficulty)
      ..writeByte(11)
      ..write(obj.fsrsState)
      ..writeByte(12)
      ..write(obj.fsrsStep)
      ..writeByte(13)
      ..write(obj.mapStage)
      ..writeByte(14)
      ..write(obj.mapStageMisses)
      ..writeByte(15)
      ..write(obj.lapses)
      ..writeByte(16)
      ..write(obj.suspended)
      ..writeByte(17)
      ..write(obj.suspendedChangedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserQuestionDataAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
