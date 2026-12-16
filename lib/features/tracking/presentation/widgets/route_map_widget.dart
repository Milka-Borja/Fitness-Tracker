import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Route;

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/fitness_components.dart';
import '../../../activity_session/presentation/controllers/training_session_controller.dart';
import '../../data/datasources/gps_datasource.dart';
import '../../domain/entities/location_point.dart';

class RouteMapWidget extends StatefulWidget {
  const RouteMapWidget({
    required this.session,
    this.dataSource,
    this.showControls = true,
    super.key,
  });

  final TrainingSessionController session;
  final GpsDataSource? dataSource;
  final bool showControls;

  @override
  RouteMapWidgetState createState() => RouteMapWidgetState();
}

class RouteMapWidgetState extends State<RouteMapWidget>
    with SingleTickerProviderStateMixin {
  late final GpsDataSource _dataSource =
      widget.dataSource ?? GpsDataSourceImpl();
  late final AnimationController _pulseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late Route _route = Route();

  StreamSubscription<LocationPoint>? _subscription;
  bool _isTracking = false;
  bool _isStarting = false;
  bool _sessionGpsStarted = false;
  Timer? _durationTimer;
  String _statusMessage = 'Presiona Iniciar';

  bool get isTracking => _isTracking;

  Future<void> startTracking() => _startTracking();

  Future<void> stopTracking() => _stopTracking();

  @override
  void dispose() {
    if (_isTracking || _isStarting || _sessionGpsStarted) {
      widget.session.stopGpsTracking();
    }
    _durationTimer?.cancel();
    unawaited(_subscription?.cancel());
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _toggleTracking() async {
    if (_isStarting) return;
    if (_isTracking) {
      await _stopTracking();
    } else {
      await _startTracking();
    }
  }

  Future<void> _startTracking() async {
    if (_isStarting || _isTracking) return;
    setState(() {
      _isStarting = true;
      _statusMessage = 'Solicitando permisos GPS...';
    });

    try {
      final hasPermission = await _dataSource.requestPermissions();
      if (!mounted) return;
      if (!hasPermission) {
        throw StateError('Permisos de ubicación denegados.');
      }

      final gpsEnabled = await _dataSource.isGpsEnabled();
      if (!mounted) return;
      if (!gpsEnabled) throw StateError('Activa el GPS para iniciar la ruta.');

      widget.session.startGpsTracking();
      _sessionGpsStarted = true;
      _route = Route(startTime: DateTime.now());
      _subscription = _dataSource.locationStream.listen(
        _recordGpsPoint,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Error en el stream GPS: $error');
          if (!mounted) return;
          setState(() => _statusMessage = 'Error de GPS: $error');
        },
      );

      if (!mounted) return;
      setState(() {
        _isTracking = true;
        _statusMessage = 'Tracking GPS';
      });
      _pulseController.repeat();
      _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _isTracking) setState(() {});
      });
    } catch (error, stackTrace) {
      debugPrint('No se pudo iniciar la ruta GPS: $error\n$stackTrace');
      if (_sessionGpsStarted) {
        widget.session.stopGpsTracking();
        _sessionGpsStarted = false;
      }
      await _subscription?.cancel();
      _subscription = null;
      if (mounted) setState(() => _statusMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  void _recordGpsPoint(LocationPoint point) {
    if (!mounted || !_isUsableGpsPoint(point)) return;

    widget.session.recordGpsPoint(point);
    setState(() {
      _route.addPoint(point);
      _statusMessage = 'Tracking - ${_route.points.length} puntos';
    });
  }

  bool _isUsableGpsPoint(LocationPoint point) {
    if (!point.accuracy.isFinite ||
        point.accuracy < 0 ||
        point.accuracy > maximumGpsAccuracyMeters) {
      return false;
    }
    if (_route.points.isEmpty) return true;

    final previous = _route.points.last;
    final distance = previous.distanceTo(point);
    final accuracyThreshold =
        (math.max(previous.accuracy, point.accuracy) * 0.25).clamp(2.0, 5.0);
    if (!distance.isFinite || distance < accuracyThreshold) return false;

    final elapsedSeconds =
        point.timestamp.difference(previous.timestamp).inMicroseconds /
        Duration.microsecondsPerSecond;
    return elapsedSeconds > 0 && distance / elapsedSeconds <= 12;
  }

  Future<void> _stopTracking() async {
    final subscription = _subscription;
    _subscription = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    _pulseController.stop();
    if (mounted) {
      setState(() {
        _isTracking = false;
        _statusMessage = 'Ruta finalizada';
      });
    }

    try {
      await subscription?.cancel();
      _route.finish();
    } catch (error, stackTrace) {
      debugPrint('No se pudo detener la ruta GPS: $error\n$stackTrace');
      if (mounted) setState(() => _statusMessage = 'Error al detener: $error');
    } finally {
      widget.session.stopGpsTracking();
      _sessionGpsStarted = false;
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'RUTA GPS',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.secondary,
                      ),
                    ),
                    if (widget.showControls)
                      FilledButton.icon(
                        onPressed: _isStarting ? null : _toggleTracking,
                        icon: Icon(
                          _isTracking
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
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
                              : AppColors.terracotta,
                          foregroundColor: _isTracking
                              ? AppColors.danger
                              : AppColors.surface,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _statusMessage,
                  style: TextStyle(
                    color: _isTracking ? AppColors.olive : AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          Container(
            height: 220,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.mapSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, _) => CustomPaint(
                      painter: RoutePainter(
                        route: Route(points: widget.session.routePoints),
                        pulseProgress: _pulseController.value,
                      ),
                    ),
                  ),
                  Positioned(top: 10, left: 10, child: _buildGpsOverlay()),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(
                          'MAPA OFFLINE',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Métricas
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildMetric(
                  icon: Icons.straighten_rounded,
                  value:
                      '${(widget.session.distanceMeters / 1000).toStringAsFixed(2)} km',
                  label: 'Distancia',
                  color: AppColors.sky,
                ),
                _buildMetric(
                  icon: Icons.timer_rounded,
                  value: _formatDuration(widget.session.gpsDuration),
                  label: 'Tiempo',
                  color: AppColors.solar,
                ),
                _buildMetric(
                  icon: Icons.speed_rounded,
                  value: '${_sessionSpeedKmh.toStringAsFixed(1)} km/h',
                  label: 'Velocidad',
                  color: AppColors.rose,
                ),
                _buildMetric(
                  icon: Icons.local_fire_department_rounded,
                  value: _sessionRouteCalories.toStringAsFixed(0),
                  label: 'Calorías',
                  color: AppColors.magenta,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  double get _sessionSpeedKmh {
    final seconds = widget.session.gpsDuration.inSeconds;
    if (seconds == 0) return 0;
    return widget.session.distanceMeters / 1000 / (seconds / 3600);
  }

  double get _sessionRouteCalories => widget.session.distanceMeters / 1000 * 60;

  Widget _buildGpsOverlay() {
    final point = _route.points.isEmpty ? null : _route.points.last;
    final positionText = point == null
        ? 'Esperando señal GPS'
        : '${point.latitude.toStringAsFixed(5)}, '
              '${point.longitude.toStringAsFixed(5)}\n'
              'Precisión ±${point.accuracy.toStringAsFixed(0)} m';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.my_location_rounded,
              size: 15,
              color: point == null ? AppColors.textMuted : AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              positionText,
              style: const TextStyle(
                color: AppColors.secondary,
                fontSize: 10,
                height: 1.3,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 16,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

class RoutePainter extends CustomPainter {
  RoutePainter({required this.route, this.pulseProgress = 0.5});

  final Route route;
  final double pulseProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()..color = AppColors.mapSurface;
    canvas.drawRect(Offset.zero & size, backgroundPaint);
    _drawGrid(canvas, size);

    if (route.points.isEmpty) {
      final textPainter = TextPainter(
        text: const TextSpan(
          text: 'Inicia la ruta para registrar el recorrido',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          (size.width - textPainter.width) / 2,
          (size.height - textPainter.height) / 2,
        ),
      );
      return;
    }

    final projectedPoints = projectPoints(size);
    final path = Path()
      ..moveTo(projectedPoints.first.dx, projectedPoints.first.dy);
    for (final pixel in projectedPoints.skip(1)) {
      path.lineTo(pixel.dx, pixel.dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.24)
        ..strokeWidth = 9
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF2DD4BF), AppColors.primaryPressed, AppColors.rose],
        ).createShader(path.getBounds().inflate(0.5))
        ..strokeWidth = 4.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final start = projectedPoints.first;
    final end = projectedPoints.last;
    _drawMarker(canvas, start, AppColors.primary, 'I');

    final pulse = pulseProgress.clamp(0.0, 1.0);
    canvas.drawCircle(
      end,
      10 + pulse * 8,
      Paint()
        ..color = AppColors.solar.withValues(alpha: 0.5 * (1 - pulse))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _drawMarker(canvas, end, AppColors.solar, 'F');
  }

  List<Offset> projectPoints(Size size) {
    if (route.points.isEmpty) return const [];

    const padding = 36.0;
    const minimumWorldExtentMeters = 40.0;
    const earthRadiusMeters = 6371000.0;
    final mapWidth = math.max(0.0, size.width - padding * 2);
    final mapHeight = math.max(0.0, size.height - padding * 2);
    final meanLatitude =
        route.points
            .map((point) => point.latitude)
            .reduce((first, second) => first + second) /
        route.points.length;
    final longitudeScale = math.cos(meanLatitude * math.pi / 180);
    final worldPoints = route.points
        .map(
          (point) => Offset(
            point.longitude *
                math.pi /
                180 *
                earthRadiusMeters *
                longitudeScale,
            point.latitude * math.pi / 180 * earthRadiusMeters,
          ),
        )
        .toList(growable: false);

    var minX = worldPoints.first.dx;
    var maxX = worldPoints.first.dx;
    var minY = worldPoints.first.dy;
    var maxY = worldPoints.first.dy;
    for (final point in worldPoints.skip(1)) {
      minX = math.min(minX, point.dx);
      maxX = math.max(maxX, point.dx);
      minY = math.min(minY, point.dy);
      maxY = math.max(maxY, point.dy);
    }

    final worldWidth = math.max(maxX - minX, minimumWorldExtentMeters);
    final worldHeight = math.max(maxY - minY, minimumWorldExtentMeters);
    final scale = math.min(mapWidth / worldWidth, mapHeight / worldHeight);
    final worldCenter = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    final screenCenter = Offset(
      padding + mapWidth / 2,
      padding + mapHeight / 2,
    );

    return worldPoints
        .map(
          (point) => Offset(
            screenCenter.dx + (point.dx - worldCenter.dx) * scale,
            screenCenter.dy - (point.dy - worldCenter.dy) * scale,
          ),
        )
        .toList(growable: false);
  }

  void _drawGrid(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF1E2026)
      ..strokeWidth = 0.7;
    const spacing = 32.0;
    for (double x = 0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final center = Offset(size.width * 0.78, size.height * 0.7);
    final radarPaint = Paint()
      ..color = const Color(0x22D99B00)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final radius in [24.0, 48.0, 72.0]) {
      canvas.drawCircle(center, radius, radarPaint);
    }
    canvas.drawLine(
      Offset(size.width * 0.12, size.height * 0.78),
      Offset(size.width * 0.42, size.height * 0.18),
      Paint()
        ..color = const Color(0x2494A3B8)
        ..strokeWidth = 2,
    );
  }

  void _drawMarker(Canvas canvas, Offset position, Color color, String label) {
    canvas.drawCircle(position, 10, Paint()..color = Colors.white);
    canvas.drawCircle(position, 6, Paint()..color = color);
    canvas.drawCircle(
      position,
      9,
      Paint()
        ..color = const Color(0xFF475569)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, position + Offset(-textPainter.width / 2, 11));
  }

  @override
  bool shouldRepaint(RoutePainter oldDelegate) => true;
}
