import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_configuration.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/fitness_components.dart';
import 'features/activity_history/data/repositories/supabase_activity_record_repository.dart';
import 'features/activity_history/domain/repositories/activity_record_repository.dart';
import 'features/activity_history/presentation/pages/activity_history_page.dart';
import 'features/activity_session/presentation/controllers/training_session_controller.dart';
import 'features/auth/data/datasources/biometric_datasource.dart';
import 'features/auth/domain/usecases/authenticate_user.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/steps/presentation/widgets/step_counter_widget.dart';
import 'features/tracking/presentation/widgets/route_map_widget.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfiguration.initialize();
  runApp(const FitnessApp());
}

class FitnessApp extends StatelessWidget {
  const FitnessApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fitness Tracker',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: SupabaseConfiguration.isConfigured
          ? const AuthWrapper()
          : const SupabaseSetupPage(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final AuthenticateUser _authenticateUser = AuthenticateUser(
    BiometricDataSourceImpl(),
  );
  late bool _hasSupabaseSession;
  String? _userId;
  bool _isBiometricVerified = false;
  bool _isBiometricAuthenticating = false;
  String? _biometricMessage;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    final auth = Supabase.instance.client.auth;
    final initialSession = auth.currentSession;
    _hasSupabaseSession = initialSession != null;
    _userId = initialSession?.user.id;
    _authSubscription = auth.onAuthStateChange.listen(_onAuthStateChanged);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _onAuthStateChanged(AuthState authState) {
    if (!mounted) return;
    final session = authState.session;
    if (session == null) {
      setState(() {
        _hasSupabaseSession = false;
        _userId = null;
        _isBiometricVerified = false;
        _isBiometricAuthenticating = false;
        _biometricMessage = null;
      });
      return;
    }

    final isNewSession = !_hasSupabaseSession || _userId != session.user.id;
    if (!isNewSession) return;

    setState(() {
      _hasSupabaseSession = true;
      _userId = session.user.id;
      if (!_isBiometricAuthenticating) {
        _isBiometricVerified = false;
        _biometricMessage = null;
      }
    });
  }

  Future<void> _authenticateBiometric() async {
    if (!mounted || _isBiometricAuthenticating) return;
    setState(() {
      _isBiometricAuthenticating = true;
      _biometricMessage = null;
    });

    try {
      final result = await _authenticateUser();
      if (!mounted) return;
      if (!result.success) {
        setState(() {
          _isBiometricVerified = false;
          _biometricMessage =
              result.message ?? 'No se pudo verificar la huella.';
          _isBiometricAuthenticating = false;
        });
        return;
      }

      final auth = Supabase.instance.client.auth;
      final existingSession = auth.currentSession;
      if (existingSession == null) {
        await auth.signInAnonymously();
      } else if (existingSession.isExpired) {
        try {
          await auth.refreshSession();
        } on AuthException {
          await auth.signOut(scope: SignOutScope.local);
          await auth.signInAnonymously();
        }
      }
      final session = auth.currentSession;
      if (session == null) {
        throw StateError('Supabase no devolvió una sesión autenticada.');
      }
      if (!mounted) return;
      setState(() {
        _hasSupabaseSession = true;
        _userId = session.user.id;
        _isBiometricVerified = true;
        _isBiometricAuthenticating = false;
      });
    } catch (error, stackTrace) {
      debugPrint(
        'Error en autenticación o sesión anónima: $error\n$stackTrace',
      );
      if (!mounted) return;
      setState(() {
        _isBiometricVerified = false;
        _biometricMessage = 'No se pudo completar el acceso. Comprueba tu conexión e inténtalo de nuevo.';
        _isBiometricAuthenticating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasSupabaseSession || !_isBiometricVerified) {
      return LoginPage(
        isAuthenticating: _isBiometricAuthenticating,
        message: _biometricMessage,
        onAuthenticate: _authenticateBiometric,
      );
    }
    return const HomePage();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _stepCounterKey = GlobalKey<StepCounterWidgetState>();
  final _routeMapKey = GlobalKey<RouteMapWidgetState>();
  late final ActivityRecordRepository _activityRecordRepository =
      SupabaseActivityRecordRepository(Supabase.instance.client);
  late final TrainingSessionController _trainingSession =
      TrainingSessionController(_activityRecordRepository);
  bool _isTrainingActive = false;
  bool _isTrainingBusy = false;

  @override
  void dispose() {
    _trainingSession.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FITNESS / DIARIO'),
        backgroundColor: AppColors.background,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Historial',
            icon: const Icon(Icons.history_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ActivityHistoryPage(
                    repository: _activityRecordRepository,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: ScreenBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              StepCounterWidget(
                key: _stepCounterKey,
                session: _trainingSession,
                showControls: false,
              ),
              const SizedBox(height: 16),
              RouteMapWidget(
                key: _routeMapKey,
                session: _trainingSession,
                showControls: false,
              ),
              const SizedBox(height: 16),
              _buildTrainingControlButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrainingControlButton() {
    return AnimatedBuilder(
      animation: _trainingSession,
      builder: (context, _) => SizedBox(
        width: double.infinity,
        child: PrimaryButton(
          label: _trainingSession.isSaving
              ? 'Guardando...'
              : _trainingSession.hasPendingSave
              ? 'Reintentar guardado'
              : _isTrainingActive
              ? 'Detener entrenamiento'
              : 'Iniciar entrenamiento',
          onPressed: _isTrainingBusy || _trainingSession.isSaving
              ? null
              : _toggleTraining,
          icon: _trainingSession.isSaving
              ? null
              : _trainingSession.hasPendingSave
              ? Icons.cloud_upload_rounded
              : _isTrainingActive
              ? Icons.stop_rounded
              : Icons.play_arrow_rounded,
          isLoading: _isTrainingBusy || _trainingSession.isSaving,
        ),
      ),
    );
  }

  Future<void> _toggleTraining() async {
    if (_trainingSession.hasPendingSave) {
      await _retryTrainingSave();
    } else if (_isTrainingActive) {
      await _stopTraining();
    } else {
      await _startTraining();
    }
  }

  Future<void> _startTraining() async {
    setState(() => _isTrainingBusy = true);
    try {
      await Future.wait<void>([
        _stepCounterKey.currentState!.startTracking(),
        _routeMapKey.currentState!.startTracking(),
      ]);
      if (!mounted) return;
      setState(() {
        _isTrainingActive = _trainingSession.hasActiveTrackers;
      });
      if (!_isTrainingActive) {
        _showTrainingMessage(
          'No se pudo iniciar ningún módulo. Revisa los permisos del dispositivo.',
          isError: true,
        );
      }
    } catch (error) {
      if (!mounted) return;
      _showTrainingMessage(
        'No se pudo iniciar el entrenamiento: $error',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isTrainingBusy = false);
    }
  }

  Future<void> _stopTraining() async {
    setState(() {
      _isTrainingBusy = true;
      _isTrainingActive = false;
    });
    try {
      await Future.wait<void>([
        _stepCounterKey.currentState!.stopTracking(),
        _routeMapKey.currentState!.stopTracking(),
      ]);
      if (!_trainingSession.hasActivity) {
        if (!mounted) return;
        _showTrainingMessage('Sesión detenida. No hubo datos para guardar.');
        return;
      }
      await _trainingSession.saveTraining();
      if (!mounted) return;
      _showTrainingMessage('Entrenamiento guardado en el historial.');
    } catch (error) {
      if (!mounted) return;
      _showTrainingMessage(
        'No se pudo guardar el entrenamiento: $error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isTrainingBusy = false);
      }
    }
  }

  Future<void> _retryTrainingSave() async {
    setState(() => _isTrainingBusy = true);
    try {
      await _trainingSession.retrySave();
      if (!mounted) return;
      _showTrainingMessage('Entrenamiento guardado en el historial.');
    } catch (error) {
      if (!mounted) return;
      _showTrainingMessage(
        'No se pudo guardar el entrenamiento: $error',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isTrainingBusy = false);
    }
  }

  void _showTrainingMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.danger : null,
      ),
    );
  }
}

class SupabaseSetupPage extends StatelessWidget {
  const SupabaseSetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off, size: 56, color: AppColors.primary),
                SizedBox(height: 16),
                Text(
                  'Configura Supabase para continuar',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 12),
                Text(
                  'Inicia la aplicación con SUPABASE_URL y '
                  'SUPABASE_PUBLISHABLE_KEY mediante --dart-define. '
                  'Usa la clave publishable/anon del proyecto; nunca una '
                  'service_role en la aplicación.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
