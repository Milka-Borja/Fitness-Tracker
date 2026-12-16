import 'dart:async';

import 'package:fitness_tracker/features/auth/domain/entities/step_data.dart';
import 'package:fitness_tracker/features/steps/data/services/physical_activity_detection_service.dart';
import 'package:fitness_tracker/features/steps/domain/entities/activity_detection_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  group('PhysicalActivityDetectionService', () {
    test(
      'debounces activity changes and reports resulting magnitude',
      () async {
        final sensorEvents = StreamController<AccelerometerEvent>.broadcast(
          sync: true,
        );
        final service = PhysicalActivityDetectionService(
          activityDebounce: const Duration(milliseconds: 25),
          accelerometerStream: (_) => sensorEvents.stream,
        );
        final states = <ActivityDetectionState>[];
        final subscription = service.states.listen(states.add);
        await service.start();

        sensorEvents.add(_event(z: 9.81));
        for (var i = 0; i < 10; i++) {
          sensorEvents.add(_event(z: 10.91));
        }
        await Future<void>.delayed(const Duration(milliseconds: 35));
        sensorEvents.add(_event(z: 10.91));
        sensorEvents.add(_event(z: 10.91));
        await Future<void>.delayed(Duration.zero);

        final changes = states.where((state) => state.activityChanged).toList();
        expect(changes, hasLength(1));
        expect(changes.single.activity, ActivityType.walking);
        expect(changes.single.magnitude, closeTo(10.91, 0.001));

        await subscription.cancel();
        await service.dispose();
        await sensorEvents.close();
      },
    );

    test(
      'keeps walking stable through quiet intervals between step impacts',
      () async {
        final sensorEvents = StreamController<AccelerometerEvent>.broadcast(
          sync: true,
        );
        final service = PhysicalActivityDetectionService(
          activityDebounce: const Duration(milliseconds: 25),
          accelerometerStream: (_) => sensorEvents.stream,
        );
        final states = <ActivityDetectionState>[];
        final subscription = service.states.listen(states.add);
        await service.start();

        for (var index = 0; index < 16; index++) {
          sensorEvents.add(_event(z: 10.6));
          sensorEvents.add(_event(z: 9.81));
        }
        await Future<void>.delayed(const Duration(milliseconds: 35));
        sensorEvents
          ..add(_event(z: 10.6))
          ..add(_event(z: 9.81));
        await Future<void>.delayed(Duration.zero);

        final changes = states
            .where((state) => state.activityChanged)
            .map((state) => state.activity)
            .toList();
        expect(changes, [ActivityType.walking]);

        await subscription.cancel();
        await service.dispose();
        await sensorEvents.close();
      },
    );

    test(
      'requires free-fall and repeated impact, then applies cooldown',
      () async {
        final sensorEvents = StreamController<AccelerometerEvent>.broadcast(
          sync: true,
        );
        final service = PhysicalActivityDetectionService(
          accelerometerStream: (_) => sensorEvents.stream,
        );
        final states = <ActivityDetectionState>[];
        final subscription = service.states.listen(states.add);
        await service.start();

        sensorEvents.add(_event(z: 0));
        sensorEvents.add(_event(z: 0));
        sensorEvents.add(_event(z: 26));
        sensorEvents.add(_event(z: 26));
        sensorEvents.add(_event(z: 0));
        sensorEvents.add(_event(z: 0));
        sensorEvents.add(_event(z: 26));
        sensorEvents.add(_event(z: 26));
        sensorEvents.add(_event(z: 26));
        await Future<void>.delayed(Duration.zero);

        final alerts = states.where((state) => state.fallDetected).toList();
        expect(alerts, hasLength(1));

        await subscription.cancel();
        await service.dispose();
        await sensorEvents.close();
      },
    );

    test('does not report impact without a preceding free-fall cue', () async {
      final sensorEvents = StreamController<AccelerometerEvent>.broadcast(
        sync: true,
      );
      final service = PhysicalActivityDetectionService(
        accelerometerStream: (_) => sensorEvents.stream,
      );
      final states = <ActivityDetectionState>[];
      final subscription = service.states.listen(states.add);
      await service.start();

      sensorEvents.add(_event(z: 26));
      sensorEvents.add(_event(z: 26));
      await Future<void>.delayed(Duration.zero);

      expect(states.where((state) => state.fallDetected), isEmpty);

      await subscription.cancel();
      await service.dispose();
      await sensorEvents.close();
    });
  });
}

AccelerometerEvent _event({required double z}) =>
    AccelerometerEvent(0, 0, z, DateTime.now());
