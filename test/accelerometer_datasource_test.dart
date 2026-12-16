import 'dart:async';

import 'package:fitness_tracker/features/auth/data/datasources/accelerometer_datasource.dart';
import 'package:fitness_tracker/features/auth/domain/entities/step_data.dart';
import 'package:fitness_tracker/features/steps/domain/entities/activity_detection_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  test(
    'counts threshold crossings with debounce and reuses ActivityType',
    () async {
      final sensorEvents = StreamController<AccelerometerEvent>.broadcast(
        sync: true,
      );
      final activityStates = StreamController<ActivityDetectionState>.broadcast(
        sync: true,
      );
      final source = AccelerometerDataSourceImpl(
        sensorEventStream: () => sensorEvents.stream,
        initialActivityStates: activityStates.stream,
        stepDebounceDuration: const Duration(milliseconds: 10),
      );
      final stepData = <StepData>[];
      final subscription = source.stepStream.listen(stepData.add);
      await source.startCounting();

      activityStates.add(
        ActivityDetectionState(
          activity: ActivityType.walking,
          magnitude: 9.81,
          smoothedDynamicMagnitude: 1.1,
          activityChanged: true,
          fallDetected: false,
          timestamp: DateTime.now(),
        ),
      );
      sensorEvents.add(_event(13));
      sensorEvents.add(_event(9.81));
      await Future<void>.delayed(const Duration(milliseconds: 15));
      sensorEvents.add(_event(13));
      await Future<void>.delayed(Duration.zero);

      expect(stepData.map((data) => data.stepCount), [1, 2]);
      expect(stepData.last.activityType, ActivityType.walking);
      expect(stepData.last.magnitude, closeTo(13, 0.001));

      await subscription.cancel();
      await source.dispose();
      await sensorEvents.close();
      await activityStates.close();
    },
  );
}

AccelerometerEvent _event(double z) =>
    AccelerometerEvent(0, 0, z, DateTime.now());
