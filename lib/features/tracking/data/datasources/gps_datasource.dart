import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../domain/entities/location_point.dart';

const maximumGpsAccuracyMeters = 25.0;

abstract class GpsDataSource {
  Future<LocationPoint?> getCurrentLocation();
  Stream<LocationPoint> get locationStream;
  Future<bool> isGpsEnabled();
  Future<bool> requestPermissions();
}

class GpsDataSourceImpl implements GpsDataSource {
  static const LocationSettings _locationSettings = LocationSettings(
    accuracy: LocationAccuracy.bestForNavigation,
    distanceFilter: 2,
  );

  @override
  Future<LocationPoint?> getCurrentLocation() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: _locationSettings,
    );
    if (!_hasAcceptableAccuracy(position.accuracy)) return null;
    return _toLocationPoint(position);
  }

  @override
  Stream<LocationPoint> get locationStream {
    return Geolocator.getPositionStream(locationSettings: _locationSettings)
        .where((position) => _hasAcceptableAccuracy(position.accuracy))
        .map(_toLocationPoint);
  }

  @override
  Future<bool> isGpsEnabled() => Geolocator.isLocationServiceEnabled();

  @override
  Future<bool> requestPermissions() async {
    var status = await Permission.locationWhenInUse.status;
    if (status.isDenied) {
      status = await Permission.locationWhenInUse.request();
    }
    return status.isGranted || status.isLimited;
  }

  LocationPoint _toLocationPoint(Position position) {
    return LocationPoint(
      latitude: position.latitude,
      longitude: position.longitude,
      altitude: position.altitude,
      speed: position.speed,
      accuracy: position.accuracy,
      timestamp: position.timestamp,
    );
  }

  bool _hasAcceptableAccuracy(double accuracy) =>
      accuracy.isFinite &&
      accuracy >= 0 &&
      accuracy <= maximumGpsAccuracyMeters;
}
