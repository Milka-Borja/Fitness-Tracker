import 'dart:async';

import 'package:sensors_plus/sensors_plus.dart';

class PhysicalActivitySensorService {
  /// La lectura directa del acelerómetro no requiere permiso de ejecución.
  Future<bool> isAccelerometerAvailable({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    try {
      await accelerometerEventStream().first.timeout(timeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }
}
