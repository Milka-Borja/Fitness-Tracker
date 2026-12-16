import '../entities/activity_record.dart';

abstract interface class ActivityRecordRepository {
  Future<ActivityRecord> createRecord(ActivityRecord record);
  Future<List<ActivityRecord>> listHistory({int limit = 100});
  Future<ActivityRecord> updateRecord(ActivityRecord record);
  Future<void> deleteRecord(int id);
}

class ActivityHistoryException implements Exception {
  const ActivityHistoryException(this.message);

  final String message;

  @override
  String toString() => message;
}
