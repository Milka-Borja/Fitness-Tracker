import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/fitness_components.dart';
import '../../../activity_session/presentation/controllers/training_session_controller.dart';
import '../../../auth/data/datasources/accelerometer_datasource.dart';
import '../../../auth/domain/entities/step_data.dart';
import '../../data/services/physical_activity_detection_service.dart';
import '../../data/services/voice_alert_service.dart';
import '../../domain/entities/activity_detection_state.dart';
import 'runner_avatar.dart';

/// Widget que muestra pasos y actividad detectados con sensors_plus.
class StepCounterWidget extends StatefulWidget {
  const StepCounterWidget({
    required this.session,
    this.stepDataSource,
    this.activityDetector,
    this.voiceAnnouncer,
    this.showControls = true,
    this.showRunnerAvatar = true,
    super.key,
  });

  final TrainingSessionController session;
  final AccelerometerDataSource? stepDataSource;
  final PhysicalActivityDetectionService? activityDetector;
  final ActivityVoiceAnnouncer? voiceAnnouncer;
  final bool showControls;
  final bool showRunnerAvatar;

  @override
  StepCounterWidgetState createState() => StepCounterWidgetState();
}

class StepCounterWidgetState extends State<StepCounterWidget> {
  late final PhysicalActivityDetectionService _activityDetector =
      widget.activityDetector ?? PhysicalActivityDetectionService();
  late final AccelerometerDataSource _dataSource =
      widget.stepDataSource ??
      AccelerometerDataSourceImpl(
        initialActivityStates: _activityDetector.states,
      );
  late final ActivityVoiceAnnouncer _voiceAlerts =
      widget.voiceAnnouncer ?? VoiceAlertService();

  StreamSubscription<StepData>? _subscription;
  StreamSubscription<ActivityDetectionState>? _activitySubscription;
  Timer? _fallReminderTimer;
  NavigatorState? _fallDialogNavigator;
  StepData? _currentData;
  ActivityDetectionState? _detectionState;
  bool _isTracking = false;
  bool _isStarting = false;
  bool _isFallDialogOpen = false;
  bool _isFallActive = false;
  bool _stepCountingStarted = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepareVoiceAlerts());
  }

  Future<void> _prepareVoiceAlerts() async {
    try {
      await _voiceAlerts.initialize();
    } catch (error, stackTrace) {
      debugPrint('No se pudo preparar la síntesis de voz: $error\n$stackTrace');
      _showTrackingError('No se pudo preparar la síntesis de voz: $error');
    }
  }

  bool get isTracking => _isTracking;

  Future<void> startTracking() => _startTracking();

  Future<void> stopTracking() => _stopTracking();

  @override
  void dispose() {
    if (_isTracking || _isStarting) widget.session.stopStepTracking();
    _cancelFallReminder();
    if (_isFallDialogOpen && (_fallDialogNavigator?.mounted ?? false)) {
      _fallDialogNavigator!.pop();
    }
    unawaited(
      _stopTrackingResources(
        disposeDetector: true,
        disposeDataSource: true,
      ).catchError((Object error, StackTrace stackTrace) {
        debugPrint('Error al liberar el detector: $error');
      }),
    );
    unawaited(
      _voiceAlerts.stop().catchError((Object error, StackTrace stackTrace) {
        debugPrint('Error al detener la síntesis de voz: $error');
      }),
    );
    super.dispose();
  }

  void _toggleTracking() {
    if (_isStarting) return;
    if (_isTracking) {
      _stopTracking();
    } else {
      _startTracking();
    }
  }

  Future<void> _startTracking() async {
    if (_isStarting || _isTracking) return;
    setState(() {
      _isStarting = true;
      _currentData = null;
      _detectionState = null;
      _isFallActive = false;
    });

    try {
      widget.session.startStepTracking();
      _subscription = _dataSource.stepStream.listen(
        (data) {
          if (!mounted) return;
          widget.session.recordStepData(data);
          setState(() {
            _currentData = data;
          });
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Error en el stream de pasos: $error');
          _showTrackingError('No se pudieron leer los pasos');
        },
      );
      await _dataSource.startCounting();
      _stepCountingStarted = true;
      if (!mounted) {
        await _stopTrackingResources();
        widget.session.stopStepTracking();
        return;
      }

      _activitySubscription = _activityDetector.states.listen(
        _onDetectionState,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Error en el stream de actividad: $error');
          _showTrackingError('No se pudo leer el acelerómetro');
        },
      );
      await _activityDetector.start();

      if (!mounted) {
        await _stopTrackingResources();
        widget.session.stopStepTracking();
        return;
      }
      setState(() {
        _isTracking = true;
      });
    } catch (error, stackTrace) {
      debugPrint('No se pudo iniciar el seguimiento: $error\n$stackTrace');
      await _stopTrackingResources();
      widget.session.stopStepTracking();
      _showTrackingError('No se pudo iniciar el seguimiento: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isStarting = false;
        });
      }
    }
  }

  Future<void> _stopTracking() async {
    if (mounted) {
      setState(() {
        _isTracking = false;
      });
    }

    try {
      await _stopTrackingResources();
    } catch (error, stackTrace) {
      debugPrint('No se pudo detener el seguimiento: $error\n$stackTrace');
      _showTrackingError('No se pudo detener el seguimiento: $error');
    } finally {
      widget.session.stopStepTracking();
    }

    if (!mounted) return;
    setState(() {
      _isTracking = false;
      _detectionState = null;
      _isFallActive = false;
    });
  }

  Future<void> _stopTrackingResources({
    bool disposeDetector = false,
    bool disposeDataSource = false,
  }) async {
    final stepSubscription = _subscription;
    final activitySubscription = _activitySubscription;
    _subscription = null;
    _activitySubscription = null;
    await stepSubscription?.cancel();
    await activitySubscription?.cancel();

    final stops = <Future<void>>[];
    if (_stepCountingStarted) {
      _stepCountingStarted = false;
      stops.add(
        disposeDataSource ? _dataSource.dispose() : _dataSource.stopCounting(),
      );
    } else if (disposeDataSource) {
      stops.add(_dataSource.dispose());
    }
    stops.add(
      disposeDetector ? _activityDetector.dispose() : _activityDetector.stop(),
    );
    await Future.wait(stops);
  }

  void _onDetectionState(ActivityDetectionState state) {
    if (!mounted) return;
    widget.session.recordActivityState(state);

    if (state.activityChanged) {
      _reportVoiceAlert(_voiceAlerts.announceActivityChange(state.activity));
    }
    if (state.fallDetected) {
      _isFallActive = true;
      _reportVoiceAlert(_voiceAlerts.announceFallAlert());
      unawaited(_showFallDialog());
    }

    if (_detectionState == null ||
        state.activityChanged ||
        state.fallDetected) {
      setState(() {
        _detectionState = state;
      });
    }
  }

  void _reportVoiceAlert(Future<void> announcement) {
    unawaited(
      announcement.catchError((Object error, StackTrace stackTrace) {
        debugPrint('No se pudo reproducir el aviso de voz: $error');
        _showTrackingError('No se pudo reproducir el aviso de voz');
      }),
    );
  }

  void _showTrackingError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.danger),
    );
  }

  Future<void> _showFallDialog() async {
    if (!mounted || _isFallDialogOpen) return;
    _isFallDialogOpen = true;
    var showReminder = false;
    var showHelpInstructions = false;
    StateSetter? updateDialog;
    _fallDialogNavigator = Navigator.of(context, rootNavigator: true);

    _fallReminderTimer = Timer(const Duration(seconds: 15), () {
      if (!mounted || !_isFallDialogOpen) return;
      updateDialog?.call(() {
        showReminder = true;
      });
    });

    try {
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isDismissible: false,
        enableDrag: false,
        barrierColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => PopScope(
          canPop: false,
          child: StatefulBuilder(
            builder: (context, setSheetState) {
              updateDialog = setSheetState;
              final message = showHelpInstructions
                  ? 'Pide ayuda a alguien cercano o llama al número de '
                        'emergencias local si lo necesitas.'
                  : showReminder
                  ? 'Aún no has confirmado tu estado. Toca «Estoy bien» '
                        'o indica que necesitas ayuda.'
                  : 'Se detectó una posible caída. ¿Estás bien?';

              return Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: AppColors.danger.withValues(alpha: 0.7),
                      width: 1.5,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 20,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.dangerSurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.danger,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                showHelpInstructions
                                    ? 'Solicita ayuda'
                                    : 'Posible caída',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          message,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 18),
                        if (showHelpInstructions)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => _closeFallDialog(sheetContext),
                              child: const Text('Cerrar'),
                            ),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () =>
                                      _closeFallDialog(sheetContext),
                                  child: const Text('Estoy bien'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () {
                                    _cancelFallReminder();
                                    setSheetState(() {
                                      showHelpInstructions = true;
                                    });
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.danger,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Necesito ayuda'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    } finally {
      _cancelFallReminder();
      _isFallDialogOpen = false;
      _fallDialogNavigator = null;
      if (mounted && _isFallActive) {
        setState(() {
          _isFallActive = false;
        });
      }
    }
  }

  void _closeFallDialog(BuildContext dialogContext) {
    _cancelFallReminder();
    Navigator.of(dialogContext, rootNavigator: true).pop();
  }

  void _cancelFallReminder() {
    _fallReminderTimer?.cancel();
    _fallReminderTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final activityType =
        _detectionState?.activity ??
        _currentData?.activityType ??
        widget.session.activityType;
    final fallDetected = _isFallActive;
    final runnerState = runnerStateForActivity(
      activityType,
      fallDetected: fallDetected,
    );

    return GlassCard(
      child: Column(
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.directions_walk_rounded,
                    color: AppColors.primary,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'CONTADOR DE PASOS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              if (widget.showControls)
                FilledButton.icon(
                  onPressed: _isStarting ? null : _toggleTracking,
                  icon: Icon(
                    _isTracking ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    _isStarting
                        ? 'Iniciando...'
                        : _isTracking
                        ? 'Detener'
                        : 'Iniciar',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _isTracking
                        ? AppColors.dangerSurface
                        : AppColors.solar,
                    foregroundColor: _isTracking
                        ? AppColors.danger
                        : AppColors.solarText,
                  ),
                ),
            ],
          ),
          const Divider(),

          // Contador
          SizedBox(
            height: 210,
            child: Row(
              children: [
                if (widget.showRunnerAvatar)
                  Expanded(
                    child: RunnerAvatar(state: runnerState),
                  ),
                const SizedBox(width: 8),
                SizedBox.square(
                  dimension: 132,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.square(
                        dimension: 132,
                        child: CustomPaint(
                          painter: _StepProgressPainter(
                            progress: (widget.session.stepCount / 10000).clamp(
                              0.0,
                              1.0,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${widget.session.stepCount}',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontSize: 38,
                                      fontWeight: FontWeight.w800,
                                      height: 1,
                                      color: AppColors.secondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                            Text(
                              'pasos',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppColors.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Indicadores
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildActivityChip(activityType, fallDetected: fallDetected),
              _buildInfoChip(
                icon: Icons.local_fire_department_rounded,
                label:
                    '${_currentData?.estimatedCalories.toStringAsFixed(1) ?? "0"} cal',
                color: AppColors.magenta,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActivityChip(
    ActivityType? activityType, {
    required bool fallDetected,
  }) {
    final color = fallDetected
        ? AppColors.danger
        : switch (activityType) {
            ActivityType.running => AppColors.rose,
            ActivityType.walking => AppColors.primary,
            ActivityType.stationary || null => AppColors.sky,
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ActivityAnimation(
            key: ValueKey(activityType),
            activityType: activityType,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            _getActivityLabel(activityType, fallDetected: fallDetected),
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  String _getActivityLabel(ActivityType? type, {required bool fallDetected}) {
    if (fallDetected) return 'Caída';

    switch (type) {
      case ActivityType.walking:
        return 'Caminando';
      case ActivityType.running:
        return 'Corriendo';
      case ActivityType.stationary:
        return 'Quieto';
      default:
        return 'Detectando...';
    }
  }
}

class _StepProgressPainter extends CustomPainter {
  const _StepProgressPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 6;
    const startAngle = -1.5707963267948966;
    const sweepAngle = 6.283185307179586;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF252830)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9,
    );

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle * progress,
      false,
      Paint()
        ..shader = const SweepGradient(
          startAngle: 0,
          endAngle: sweepAngle,
          colors: [
            Color(0xFF45EBA5),
            Color(0xFF38BDF8),
            AppColors.rose,
            AppColors.magenta,
            Color(0xFF45EBA5),
          ],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _StepProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _ActivityAnimation extends StatefulWidget {
  const _ActivityAnimation({
    required this.activityType,
    required this.color,
    super.key,
  });

  final ActivityType? activityType;
  final Color color;

  @override
  State<_ActivityAnimation> createState() => _ActivityAnimationState();
}

class _ActivityAnimationState extends State<_ActivityAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration);
    _configureAnimation();
  }

  Duration get _duration {
    switch (widget.activityType) {
      case ActivityType.running:
        return const Duration(milliseconds: 420);
      case ActivityType.walking:
        return const Duration(milliseconds: 720);
      case ActivityType.stationary:
      default:
        return const Duration(milliseconds: 1400);
    }
  }

  void _configureAnimation() {
    if (widget.activityType == null) {
      _controller.stop();
      return;
    }
    _controller
      ..duration = _duration
      ..forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant _ActivityAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activityType != widget.activityType) {
      _configureAnimation();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  IconData get _icon {
    switch (widget.activityType) {
      case ActivityType.walking:
        return Icons.directions_walk_rounded;
      case ActivityType.running:
        return Icons.directions_run_rounded;
      case ActivityType.stationary:
        return Icons.self_improvement_rounded;
      default:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final progress = _controller.value;
        final isRunning = widget.activityType == ActivityType.running;
        final isWalking = widget.activityType == ActivityType.walking;
        final isStationary = widget.activityType == ActivityType.stationary;

        final movement = isRunning
            ? -4.0 * progress
            : isWalking
            ? -3.0 * progress
            : 0.0;
        final scale = isStationary
            ? 0.92 + (0.08 * progress)
            : 0.96 + (0.04 * progress);

        return Transform.translate(
          offset: Offset(isRunning ? 2.0 * progress : 0, movement),
          child: Transform.scale(
            scale: scale,
            child: Icon(_icon, size: 20, color: widget.color),
          ),
        );
      },
    );
  }
}
