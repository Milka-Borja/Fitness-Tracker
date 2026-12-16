import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

import '../../../steps/domain/entities/activity_detection_state.dart';
import '../../domain/entities/step_data.dart';

abstract class AccelerometerDataSource {
  Stream<StepData> get stepStream;
  Future<void> startCounting();
  Future<void> stopCounting();
  Future<void> dispose();
}

class AccelerometerDataSourceImpl implements AccelerometerDataSource {
  AccelerometerDataSourceImpl({
    Stream<ActivityDetectionState>? initialActivityStates,
    Stream<AccelerometerEvent> Function()? sensorEventStream,
    Duration stepDebounceDuration = const Duration(milliseconds: 300),
  }) : _activityStates = initialActivityStates,
       _accelerometerStream = sensorEventStream,
       _stepDebounce = stepDebounceDuration;

  static const double _stepThreshold = 12.0;
  static const int _emitEverySamples = 3;

  final Stream<ActivityDetectionState>? _activityStates;
  final Stream<AccelerometerEvent> Function()? _accelerometerStream;
  final Duration _stepDebounce;
  final StreamController<StepData> _steps =
      StreamController<StepData>.broadcast();
  final Stopwatch _clock = Stopwatch()..start();

  StreamSubscription<AccelerometerEvent>? _sensorSubscription;
  StreamSubscription<ActivityDetectionState>? _activitySubscription;
  int _stepCount = 0;
  int _sampleCount = 0;
  double _previousMagnitude = 9.81;
  double _magnitude = 9.81;
  Duration? _lastStepAt;
  ActivityType _activityType = ActivityType.stationary;
  bool _disposed = false;

  @override
  Stream<StepData> get stepStream => _steps.stream;

  @override
  Future<void> startCounting() async {
    if (_disposed) {
      throw StateError('El contador de pasos ya fue cerrado.');
    }
    if (_sensorSubscription != null) return;

    _stepCount = 0;
    _sampleCount = 0;
    _previousMagnitude = 9.81;
    _lastStepAt = null;
    _activityType = ActivityType.stationary;
    _activitySubscription = _activityStates?.listen((state) {
      _activityType = state.activity;
    });
    final events = _accelerometerStream?.call() ?? accelerometerEventStream();
    _sensorSubscription = events.listen(
      _handleAccelerometerEvent,
      onError: (Object error, StackTrace stackTrace) {
        _steps.addError(error, stackTrace);
      },
    );
  }

  void _handleAccelerometerEvent(AccelerometerEvent event) {
    final magnitude = math.sqrt(
      event.x * event.x + event.y * event.y + event.z * event.z,
    );
    final now = _clock.elapsed;
    final crossedStepThreshold =
        magnitude > _stepThreshold && _previousMagnitude <= _stepThreshold;
    final outsideStepDebounce =
        _lastStepAt == null || now - _lastStepAt! >= _stepDebounce;
    final detectedStep = crossedStepThreshold && outsideStepDebounce;

    if (detectedStep) {
      _stepCount++;
      _lastStepAt = now;
    }
    _previousMagnitude = magnitude;
    _magnitude = magnitude;
    _sampleCount++;

    if (detectedStep || _sampleCount >= _emitEverySamples) {
      _sampleCount = 0;
      _steps.add(
        StepData(
          stepCount: _stepCount,
          activityType: _activityType,
          magnitude: _magnitude,
        ),
      );
    }
  }

  @override
  Future<void> stopCounting() async {
    final subscriptions = <StreamSubscription<dynamic>>[
      ?_sensorSubscription,
      ?_activitySubscription,
    ];
    _sensorSubscription = null;
    _activitySubscription = null;
    await Future.wait(
      subscriptions.map((subscription) => subscription.cancel()),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await stopCounting();
    _disposed = true;
    await _steps.close();
  }
}
