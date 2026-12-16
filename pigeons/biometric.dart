import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    input: 'pigeons/biometric.dart',
    dartOut: 'lib/core/platform/biometric.g.dart',
    kotlinOut: 'android/app/src/main/kotlin/com/tuinstituto/fitness_tracker/Biometric.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.tuinstituto.fitness_tracker'),
  ),
)
class BiometricOperationResult {
  BiometricOperationResult({required this.success, required this.message});

  bool success;
  String message;
}

@HostApi()
abstract class BiometricHostApi {
  bool checkBiometricSupport();

  @asyncCallback
  BiometricOperationResult authenticate();
}
