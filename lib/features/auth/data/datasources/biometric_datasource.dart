import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/platform/biometric.g.dart';
import '../../domain/entities/auth_result.dart';

/// DataSource Flutter para autenticación biométrica mediante la API Pigeon.
abstract class BiometricDataSource {
  Future<bool> canAuthenticate();
  Future<AuthResult> authenticate();
}

class BiometricDataSourceImpl implements BiometricDataSource {
  final BiometricHostApi _api = BiometricHostApi();

  @override
  Future<bool> canAuthenticate() async {
    try {
      return await _api.checkBiometricSupport();
    } on PlatformException catch (error) {
      debugPrint('Error verificando biometría: ${error.message}');
      return false;
    }
  }

  @override
  Future<AuthResult> authenticate() async {
    try {
      final result = await _api.authenticate();
      return AuthResult(success: result.success, message: result.message);
    } on PlatformException catch (error) {
      return AuthResult(success: false, message: 'Error: ${error.message}');
    }
  }
}
