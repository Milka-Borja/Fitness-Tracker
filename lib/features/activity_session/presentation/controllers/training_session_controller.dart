import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../activity_history/domain/entities/activity_record.dart';
import '../../../activity_history/domain/repositories/activity_record_repository.dart';
import '../../../auth/domain/entities/step_data.dart';
import '../../../steps/domain/entities/activity_detection_state.dart';
import '../../../tracking/domain/entities/location_point.dart';

class TrainingSessionController extends ChangeNotifier {
  TrainingSessionController(this._repository);

  final ActivityRecordRepository _repository;
  final Stopwatch _activeDuration = Stopwatch();
  final Stopwatch _gpsDuration = Stopwatch();
  final Set<_TrainingModule> _activeModules = {};
  final List<LocationPoint> _routePoints = [];
  final Map<ActivityType, int> _activitySamples = {};

  ActivityRecord? _pendingRecord;
  DateTime? _startedAt;
  LocationPoint? _lastGpsPoint;
  ActivityType _activityType = ActivityType.stationary;
  int _stepCount = 0;
  int _stepOffset = 0;
  double _distanceMeters = 0;
  bool _hadFallAlert = false;
  bool _isSaving = false;
  bool _isDisposed = false;
  String? _errorMessage;

  int get stepCount => _stepCount;
  ActivityType get activityType => _activityType;
  double get distanceMeters => _distanceMeters;
  double get calories =>
      math.max(_stepCount * 0.04, _distanceMeters / 1000 * 60);
  Duration get duration => _activeDuration.elapsed;
  Duration get gpsDuration => _gpsDuration.elapsed;
  bool get hadFallAlert => _hadFallAlert;
  List<LocationPoint> get routePoints => List.unmodifiable(_routePoints);
  DateTime? get startedAt => _startedAt;
  bool get isStepTracking => _activeModules.contains(_TrainingModule.steps);
  bool get isGpsTracking => _activeModules.contains(_TrainingModule.gps);
  bool get hasActiveTrackers => _activeModules.isNotEmpty;
  bool get isSaving => _isSaving;
  bool get hasPendingSave => _pendingRecord != null;
  String? get errorMessage => _errorMessage;
  bool get hasActivity =>
      _stepCount > 0 ||
      _activityType != ActivityType.stationary ||
      _hadFallAlert ||
      _routePoints.isNotEmpty;
  bool get canSave => hasActivity && !hasActiveTrackers && !_isSaving;

  void startStepTracking() {
    _ensureNotDisposed();
    if (isStepTracking) return;
    _ensureNoPendingSave();
    _beginSessionIfNeeded();
    _stepOffset = _stepCount;
    _startActiveDuration();
    _activeModules.add(_TrainingModule.steps);
    _notifyListeners();
  }

  void stopStepTracking() {
    if (!isStepTracking) return;
    _activeModules.remove(_TrainingModule.steps);
    _pauseActiveDurationIfIdle();
    _notifyListeners();
  }

  void recordStepData(StepData data) {
    if (!isStepTracking) return;
    _stepCount = _stepOffset + data.stepCount;
    _recordActivitySample(data.activityType);
    _notifyListeners();
  }

  void recordActivityState(ActivityDetectionState state) {
    if (!isStepTracking) return;
    _recordActivitySample(state.activity);
    if (state.fallDetected) _hadFallAlert = true;
    if (state.activityChanged || state.fallDetected) _notifyListeners();
  }

  void startGpsTracking() {
    _ensureNotDisposed();
    if (isGpsTracking) return;
    _ensureNoPendingSave();
    _beginSessionIfNeeded();
    _lastGpsPoint = null;
    if (!_gpsDuration.isRunning) _gpsDuration.start();
    _startActiveDuration();
    _activeModules.add(_TrainingModule.gps);
    _notifyListeners();
  }

  void stopGpsTracking() {
    if (!isGpsTracking) return;
    _activeModules.remove(_TrainingModule.gps);
    _lastGpsPoint = null;
    _gpsDuration.stop();
    _pauseActiveDurationIfIdle();
    _notifyListeners();
  }

  void recordGpsPoint(LocationPoint point) {
    if (!isGpsTracking) return;
    final previous = _lastGpsPoint;
    _lastGpsPoint = point;
    if (previous != null) {
      final distance = previous.distanceTo(point);
      if (distance < 2) return;
      _distanceMeters += distance;
    }
    _routePoints.add(point);
    _notifyListeners();
  }

  Future<ActivityRecord> saveTraining() async {
    if (_pendingRecord == null) {
      if (hasActiveTrackers) {
        throw const TrainingSessionException(
          'Detén el contador de pasos y la ruta GPS antes de guardar.',
        );
      }
      if (!hasActivity || _startedAt == null) {
        throw const TrainingSessionException(
          'La sesión todavía no tiene actividad para guardar.',
        );
      }
      _pendingRecord = ActivityRecord(
        activityType: _recordActivityType,
        stepCount: _stepCount,
        distanceMeters: _distanceMeters,
        calories: calories,
        durationSeconds: _activeDuration.elapsed.inSeconds,
        hadFallAlert: _hadFallAlert,
        createdAt: _startedAt!,
        routePoints: List.unmodifiable(_routePoints),
      );
    }
    return _persistPendingRecord();
  }

  Future<ActivityRecord> retrySave() {
    if (_pendingRecord == null) {
      throw const TrainingSessionException('No hay un guardado pendiente.');
    }
    return _persistPendingRecord();
  }

  Future<ActivityRecord> _persistPendingRecord() async {
    final record = _pendingRecord;
    if (record == null) {
      throw const TrainingSessionException('No hay un guardado pendiente.');
    }

    _isSaving = true;
    _errorMessage = null;
    _notifyListeners();
    try {
      final savedRecord = await _repository.createRecord(record);
      _resetSession();
      _notifyListeners();
      return savedRecord;
    } catch (error) {
      _isSaving = false;
      _errorMessage = 'No se pudo guardar el entrenamiento: $error';
      _notifyListeners();
      rethrow;
    }
  }

  ActivityType get _recordActivityType {
    var predominantActivity = _activityType;
    var predominantCount = 0;
    for (final entry in _activitySamples.entries) {
      if (entry.value > predominantCount) {
        predominantActivity = entry.key;
        predominantCount = entry.value;
      }
    }

    if (predominantActivity != ActivityType.stationary ||
        _distanceMeters == 0) {
      return predominantActivity;
    }
    final hours = _gpsDuration.elapsed.inSeconds / 3600;
    final speedKmh = hours == 0 ? 0 : _distanceMeters / 1000 / hours;
    return speedKmh >= 8 ? ActivityType.running : ActivityType.walking;
  }

  void _recordActivitySample(ActivityType activity) {
    _activityType = activity;
    _activitySamples.update(activity, (count) => count + 1, ifAbsent: () => 1);
  }

  void _beginSessionIfNeeded() {
    if (_startedAt != null) return;
    _startedAt = DateTime.now();
    _activeDuration.reset();
    _stepCount = 0;
    _stepOffset = 0;
    _distanceMeters = 0;
    _activityType = ActivityType.stationary;
    _hadFallAlert = false;
    _activitySamples.clear();
    _routePoints.clear();
  }

  void _startActiveDuration() {
    if (!_activeDuration.isRunning) _activeDuration.start();
  }

  void _pauseActiveDurationIfIdle() {
    if (_activeModules.isEmpty) _activeDuration.stop();
  }

  void _ensureNoPendingSave() {
    if (_pendingRecord != null) {
      throw const TrainingSessionException(
        'Reintenta o descarta el guardado pendiente antes de continuar.',
      );
    }
  }

  void _ensureNotDisposed() {
    if (_isDisposed) {
      throw StateError('La sesión de entrenamiento ya fue cerrada.');
    }
  }

  void _notifyListeners() {
    if (!_isDisposed) notifyListeners();
  }

  void _resetSession() {
    _pendingRecord = null;
    _startedAt = null;
    _lastGpsPoint = null;
    _activityType = ActivityType.stationary;
    _activitySamples.clear();
    _stepCount = 0;
    _stepOffset = 0;
    _distanceMeters = 0;
    _hadFallAlert = false;
    _isSaving = false;
    _errorMessage = null;
    _routePoints.clear();
    _activeDuration
      ..stop()
      ..reset();
    _gpsDuration
      ..stop()
      ..reset();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _activeDuration.stop();
    _gpsDuration.stop();
    super.dispose();
  }
}

enum _TrainingModule { steps, gps }

class TrainingSessionException implements Exception {
  const TrainingSessionException(this.message);

  final String message;

  @override
  String toString() => message;
}
