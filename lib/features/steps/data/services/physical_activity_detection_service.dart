import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

import '../../../auth/domain/entities/step_data.dart';
import '../../domain/entities/activity_detection_state.dart';

class PhysicalActivityDetectionService {
  PhysicalActivityDetectionService({
    this._samplingPeriod = const Duration(milliseconds: 50),
    this._activityDebounce = const Duration(milliseconds: 1100),
    Stream<AccelerometerEvent> Function(Duration samplingPeriod)?
    accelerometerStream,
  }) : _eventStream = accelerometerStream;

  static const double _gravity = 9.81;
  static const int _smoothingWindowSize = 14;
  static const double _stationaryToWalkingThreshold = 0.35;
  static const double _walkingToStationaryThreshold = 0.22;
  static const double _walkingToRunningThreshold = 1.6;
  static const double _runningToWalkingThreshold = 1.2;
  static const double _freeFallThreshold = 0.5 * _gravity;
  static const double _impactThreshold = 2.5 * _gravity;
  static const Duration _freeFallImpactWindow = Duration(milliseconds: 1200);
  static const Duration _impactNoiseWindow = Duration(milliseconds: 100);
  static const Duration _fallCooldown = Duration(seconds: 30);

  final Duration _samplingPeriod;
  final Duration _activityDebounce;
  final Stream<AccelerometerEvent> Function(Duration samplingPeriod)?
  _eventStream;
  final StreamController<ActivityDetectionState> _states =
      StreamController<ActivityDetectionState>.broadcast();
  final Stopwatch _clock = Stopwatch()..start();
  final Queue<double> _dynamicMagnitudes = Queue<double>();
  final Queue<Duration> _impactSamples = Queue<Duration>();

  StreamSubscription<AccelerometerEvent>? _subscription;
  ActivityType _activity = ActivityType.stationary;
  ActivityType? _candidateActivity;
  Duration? _candidateSince;
  Duration? _lastFreeFallAt;
  Duration? _lastFallAt;
  int _consecutiveFreeFallSamples = 0;
  bool _disposed = false;

  /// Emits the current smoothed readings, including stable state and event edges.
  Stream<ActivityDetectionState> get states => _states.stream;

  Future<void> start() async {
    if (_disposed) {
      throw StateError('El servicio de detección ya fue cerrado.');
    }
    if (_subscription != null) return;

    _dynamicMagnitudes.clear();
    _activity = ActivityType.stationary;
    _candidateActivity = null;
    _candidateSince = null;
    _lastFreeFallAt = null;
    _consecutiveFreeFallSamples = 0;
    _impactSamples.clear();

    final events =
        _eventStream?.call(_samplingPeriod) ??
        accelerometerEventStream(samplingPeriod: _samplingPeriod);
    _subscription = events.listen(
      _handleAccelerometerEvent,
      onError: (Object error, StackTrace stackTrace) {
        _states.addError(error, stackTrace);
      },
    );
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    await stop();
    _disposed = true;
    await _states.close();
  }

  void _handleAccelerometerEvent(AccelerometerEvent event) {
    final magnitude = math.sqrt(
      event.x * event.x + event.y * event.y + event.z * event.z,
    );
    final dynamicMagnitude = (magnitude - _gravity).abs();
    _addToSmoothingWindow(dynamicMagnitude);
    final smoothedDynamicMagnitude = _dynamicEnergy;
    final activityChanged = _updateActivity(smoothedDynamicMagnitude);
    final fallDetected = _updateFallDetection(magnitude);

    _states.add(
      ActivityDetectionState(
        activity: _activity,
        magnitude: magnitude,
        smoothedDynamicMagnitude: smoothedDynamicMagnitude,
        activityChanged: activityChanged,
        fallDetected: fallDetected,
        timestamp: DateTime.now(),
      ),
    );
  }

  void _addToSmoothingWindow(double dynamicMagnitude) {
    _dynamicMagnitudes.addLast(dynamicMagnitude);
    if (_dynamicMagnitudes.length > _smoothingWindowSize) {
      _dynamicMagnitudes.removeFirst();
    }
  }

  double get _dynamicEnergy {
    final meanSquare =
        _dynamicMagnitudes.fold<double>(
          0,
          (sum, value) => sum + value * value,
        ) /
        _dynamicMagnitudes.length;
    return math.sqrt(meanSquare);
  }

  bool _updateActivity(double smoothedDynamicMagnitude) {
    final classifiedActivity = _classifyActivity(smoothedDynamicMagnitude);

    if (classifiedActivity == _activity) {
      _candidateActivity = null;
      _candidateSince = null;
      return false;
    }

    final now = _clock.elapsed;
    if (_candidateActivity != classifiedActivity) {
      _candidateActivity = classifiedActivity;
      _candidateSince = now;
      return false;
    }

    if (now - _candidateSince! < _activityDebounce) return false;

    _activity = classifiedActivity;
    _candidateActivity = null;
    _candidateSince = null;
    return true;
  }

  ActivityType _classifyActivity(double dynamicEnergy) {
    if (_activity == ActivityType.stationary) {
      if (dynamicEnergy >= _walkingToRunningThreshold) {
        return ActivityType.running;
      }
      return dynamicEnergy >= _stationaryToWalkingThreshold
          ? ActivityType.walking
          : ActivityType.stationary;
    }

    if (_activity == ActivityType.walking) {
      if (dynamicEnergy < _walkingToStationaryThreshold) {
        return ActivityType.stationary;
      }
      return dynamicEnergy >= _walkingToRunningThreshold
          ? ActivityType.running
          : ActivityType.walking;
    }

    if (dynamicEnergy < _walkingToStationaryThreshold) {
      return ActivityType.stationary;
    }
    return dynamicEnergy < _runningToWalkingThreshold
        ? ActivityType.walking
        : ActivityType.running;
  }

  bool _updateFallDetection(double magnitude) {
    final now = _clock.elapsed;
    if (magnitude < _freeFallThreshold) {
      _consecutiveFreeFallSamples++;
      if (_consecutiveFreeFallSamples >= 2) {
        _lastFreeFallAt = now;
      }
    } else {
      _consecutiveFreeFallSamples = 0;
    }

    while (_impactSamples.isNotEmpty &&
        now - _impactSamples.first > _impactNoiseWindow) {
      _impactSamples.removeFirst();
    }

    if (magnitude >= _impactThreshold) {
      _impactSamples.addLast(now);
    }

    // Exige dos muestras de impacto, caída libre reciente y cooldown cumplido.
    // El umbral conservador de 2.5 g ayuda a descartar pasos y manipulación
    // normal del teléfono; es una heurística, no un detector médico.
    final hasRecentFreeFall =
        _lastFreeFallAt != null &&
        now - _lastFreeFallAt! <= _freeFallImpactWindow;
    final hasRepeatedImpact = _impactSamples.length >= 2;
    final isOutsideCooldown =
        _lastFallAt == null || now - _lastFallAt! >= _fallCooldown;
    if (!hasRecentFreeFall || !hasRepeatedImpact || !isOutsideCooldown) {
      return false;
    }

    _lastFallAt = now;
    _lastFreeFallAt = null;
    _impactSamples.clear();
    return true;
  }
}
