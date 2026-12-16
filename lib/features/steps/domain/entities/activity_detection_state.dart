import 'package:equatable/equatable.dart';

import '../../../auth/domain/entities/step_data.dart';

class ActivityDetectionState extends Equatable {
  const ActivityDetectionState({
    required this.activity,
    required this.magnitude,
    required this.smoothedDynamicMagnitude,
    required this.activityChanged,
    required this.fallDetected,
    required this.timestamp,
  });

  final ActivityType activity;
  final double magnitude;
  final double smoothedDynamicMagnitude;

  /// Solo es true en la muestra que confirma un cambio de actividad estable.
  final bool activityChanged;

  /// Solo es true en la muestra que confirma una posible caída.
  final bool fallDetected;

  final DateTime timestamp;

  @override
  List<Object> get props => [
    activity,
    magnitude,
    smoothedDynamicMagnitude,
    activityChanged,
    fallDetected,
    timestamp,
  ];
}
