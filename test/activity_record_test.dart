import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_tracker/features/activity_history/domain/entities/activity_record.dart';
import 'package:fitness_tracker/features/auth/domain/entities/step_data.dart';
import 'package:fitness_tracker/features/tracking/domain/entities/location_point.dart';

void main() {
  group('ActivityRecord JSON conversion', () {
    test('round trips a record using the Supabase column names', () {
      final record = ActivityRecord(
        id: 12,
        activityType: ActivityType.running,
        stepCount: 2400,
        distanceMeters: 1850.5,
        calories: 132.4,
        durationSeconds: 900,
        hadFallAlert: true,
        createdAt: DateTime.utc(2026, 12, 12, 18, 30),
        notes: 'Entrenamiento de tarde',
        routePoints: [
          LocationPoint(
            latitude: 19.4326,
            longitude: -99.1332,
            accuracy: 4.5,
            timestamp: DateTime.utc(2026, 12, 12, 18, 31),
          ),
          LocationPoint(
            latitude: 19.433,
            longitude: -99.133,
            accuracy: 5,
            timestamp: DateTime.utc(2026, 12, 12, 18, 32),
          ),
        ],
      );

      final json = record.toJson();
      final converted = ActivityRecord.fromJson(json);

      expect(json['activity_type'], 'running');
      expect(json['step_count'], 2400);
      expect(converted.id, record.id);
      expect(converted.activityType, record.activityType);
      expect(converted.stepCount, record.stepCount);
      expect(converted.distanceMeters, record.distanceMeters);
      expect(converted.calories, record.calories);
      expect(converted.durationSeconds, record.durationSeconds);
      expect(converted.hadFallAlert, record.hadFallAlert);
      expect(converted.createdAt.isAtSameMomentAs(record.createdAt), isTrue);
      expect(converted.notes, record.notes);
      expect(converted.routePoints, hasLength(2));
      expect(
        converted.routePoints.first.latitude,
        record.routePoints.first.latitude,
      );
      expect(
        converted.routePoints.first.timestamp.isAtSameMomentAs(
          record.routePoints.first.timestamp,
        ),
        isTrue,
      );
    });

    test('rejects unknown activity types instead of silently defaulting', () {
      expect(
        () => ActivityRecord.fromJson({
          'activity_type': 'cycling',
          'step_count': 10,
          'distance_meters': 100,
          'calories': 5,
          'duration_seconds': 60,
          'had_fall_alert': false,
          'created_at': '2026-12-12T18:30:00Z',
        }),
        throwsFormatException,
      );
    });
  });
}
