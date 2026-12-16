import 'package:equatable/equatable.dart';

import '../../../auth/domain/entities/step_data.dart';
import '../../../tracking/domain/entities/location_point.dart';

class ActivityRecord extends Equatable {
  const ActivityRecord({
    this.id,
    required this.activityType,
    required this.stepCount,
    required this.distanceMeters,
    required this.calories,
    required this.durationSeconds,
    required this.hadFallAlert,
    required this.createdAt,
    this.notes,
    this.routePoints = const [],
  });

  final int? id;
  final ActivityType activityType;
  final int stepCount;
  final double distanceMeters;
  final double calories;
  final int durationSeconds;
  final bool hadFallAlert;
  final DateTime createdAt;
  final String? notes;
  final List<LocationPoint> routePoints;

  factory ActivityRecord.fromJson(Map<String, dynamic> json) {
    final activityName = json['activity_type'] as String;
    final activityType = ActivityType.values.where(
      (value) => value.name == activityName,
    );
    if (activityType.isEmpty) {
      throw FormatException('Tipo de actividad desconocido: $activityName');
    }

    final routeJson = json['route_points'];
    final routePoints = routeJson == null
        ? const <LocationPoint>[]
        : routeJson is List
        ? routeJson
              .map((point) {
                if (point is! Map) {
                  throw const FormatException(
                    'Los puntos de la ruta tienen un formato inválido.',
                  );
                }
                return LocationPoint.fromMap(point);
              })
              .toList(growable: false)
        : throw const FormatException(
            'Los puntos de la ruta deben ser una lista.',
          );

    return ActivityRecord(
      id: (json['id'] as num?)?.toInt(),
      activityType: activityType.first,
      stepCount: (json['step_count'] as num).toInt(),
      distanceMeters: (json['distance_meters'] as num).toDouble(),
      calories: (json['calories'] as num).toDouble(),
      durationSeconds: (json['duration_seconds'] as num).toInt(),
      hadFallAlert: json['had_fall_alert'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      notes: json['notes'] as String?,
      routePoints: routePoints,
    );
  }

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{
      'activity_type': activityType.name,
      'step_count': stepCount,
      'distance_meters': distanceMeters,
      'calories': calories,
      'duration_seconds': durationSeconds,
      'had_fall_alert': hadFallAlert,
      'created_at': createdAt.toUtc().toIso8601String(),
      'notes': notes,
      'route_points': routePoints
          .map((point) => point.toJson())
          .toList(growable: false),
    };
    if (id != null) json['id'] = id;
    return json;
  }

  @override
  List<Object?> get props => [
    id,
    activityType,
    stepCount,
    distanceMeters,
    calories,
    durationSeconds,
    hadFallAlert,
    createdAt,
    notes,
    routePoints,
  ];
}
