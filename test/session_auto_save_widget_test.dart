import 'dart:async';

import 'package:fitness_tracker/features/activity_history/domain/entities/activity_record.dart';
import 'package:fitness_tracker/features/activity_history/domain/repositories/activity_record_repository.dart';
import 'package:fitness_tracker/features/activity_history/presentation/pages/activity_history_page.dart';
import 'package:fitness_tracker/features/activity_session/presentation/controllers/training_session_controller.dart';
import 'package:fitness_tracker/features/auth/data/datasources/accelerometer_datasource.dart';
import 'package:fitness_tracker/features/auth/domain/entities/step_data.dart';
import 'package:fitness_tracker/features/auth/presentation/pages/login_page.dart';
import 'package:fitness_tracker/core/theme/app_theme.dart';
import 'package:fitness_tracker/features/steps/data/services/physical_activity_detection_service.dart';
import 'package:fitness_tracker/features/steps/data/services/voice_alert_service.dart';
import 'package:fitness_tracker/features/steps/domain/entities/activity_detection_state.dart';
import 'package:fitness_tracker/features/steps/presentation/widgets/step_counter_widget.dart';
import 'package:fitness_tracker/features/tracking/data/datasources/gps_datasource.dart';
import 'package:fitness_tracker/features/tracking/domain/entities/location_point.dart';
import 'package:fitness_tracker/features/tracking/presentation/widgets/route_map_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  testWidgets('biometric login does not ask for email or password', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginPage(
          isAuthenticating: false,
          message: null,
          onAuthenticate: () {},
        ),
      ),
    );

    expect(find.byType(TextField), findsNothing);
    expect(find.text('Confirma tu identidad con la huella'), findsNothing);
    expect(find.byIcon(Icons.fingerprint_rounded), findsOneWidget);
    expect(find.byIcon(Icons.directions_run_rounded), findsOneWidget);
    expect(find.text('Iniciar con huella'), findsOneWidget);
  });

  testWidgets('tracking cards hide their individual start and stop buttons', (
    tester,
  ) async {
    final events = StreamController<AccelerometerEvent>.broadcast();
    final gps = _FakeGpsDataSource();
    final session = TrainingSessionController(_FakeActivityRecordRepository());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                StepCounterWidget(
                  session: session,
                  stepDataSource: _FakeAccelerometerDataSource(),
                  activityDetector: PhysicalActivityDetectionService(
                    accelerometerStream: (_) => events.stream,
                  ),
                  voiceAnnouncer: _FakeVoiceAnnouncer(),
                  showControls: false,
                ),
                RouteMapWidget(
                  session: session,
                  dataSource: gps,
                  showControls: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Iniciar'), findsNothing);
    expect(find.text('Detener'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
    await events.close();
    await gps.close();
  });

  test('stopped step and GPS modules save as one combined record', () async {
    final repository = _FakeActivityRecordRepository();
    final session = TrainingSessionController(repository);
    final firstPoint = LocationPoint(
      latitude: 19.4326,
      longitude: -99.1332,
      timestamp: DateTime.now(),
    );
    final secondPoint = LocationPoint(
      latitude: 19.433,
      longitude: -99.133,
      timestamp: DateTime.now(),
    );

    session.startStepTracking();
    session.recordStepData(
      const StepData(
        stepCount: 123,
        activityType: ActivityType.walking,
        magnitude: 13,
      ),
    );
    session.recordActivityState(
      ActivityDetectionState(
        activity: ActivityType.walking,
        magnitude: 10,
        smoothedDynamicMagnitude: 0.6,
        activityChanged: true,
        fallDetected: false,
        timestamp: DateTime.now(),
      ),
    );
    session.recordActivityState(
      ActivityDetectionState(
        activity: ActivityType.walking,
        magnitude: 10,
        smoothedDynamicMagnitude: 0.6,
        activityChanged: false,
        fallDetected: false,
        timestamp: DateTime.now(),
      ),
    );
    session.recordActivityState(
      ActivityDetectionState(
        activity: ActivityType.running,
        magnitude: 12,
        smoothedDynamicMagnitude: 2,
        activityChanged: true,
        fallDetected: false,
        timestamp: DateTime.now(),
      ),
    );
    session.stopStepTracking();
    session.startGpsTracking();
    session.recordGpsPoint(firstPoint);
    session.recordGpsPoint(secondPoint);
    session.stopGpsTracking();

    expect(repository.createdRecords, isEmpty);
    expect(session.canSave, isTrue);
    final savedRecord = await session.saveTraining();

    expect(repository.createdRecords, hasLength(1));
    expect(savedRecord.stepCount, 123);
    expect(savedRecord.activityType, ActivityType.walking);
    expect(savedRecord.distanceMeters, greaterThan(20));
    expect(savedRecord.routePoints, hasLength(2));
    expect(session.hasActivity, isFalse);
    session.dispose();
  });

  test('route projection keeps equal east-west and north-south scales', () {
    final startTime = DateTime(2026);
    final painter = RoutePainter(
      route: Route(
        points: [
          LocationPoint(latitude: 0, longitude: 0, timestamp: startTime),
          LocationPoint(
            latitude: 0.0001,
            longitude: 0,
            timestamp: startTime.add(const Duration(seconds: 1)),
          ),
          LocationPoint(
            latitude: 0,
            longitude: 0.0001,
            timestamp: startTime.add(const Duration(seconds: 2)),
          ),
        ],
      ),
    );

    final projected = painter.projectPoints(const Size(300, 300));
    final northDisplacement = projected[0].dy - projected[1].dy;
    final eastDisplacement = projected[2].dx - projected[0].dx;

    expect(northDisplacement, greaterThan(0));
    expect(eastDisplacement, greaterThan(0));
    expect(eastDisplacement, closeTo(northDisplacement, 0.1));
  });

  testWidgets('walking is announced after the detector debounce', (
    tester,
  ) async {
    final elapsed = Stopwatch()..start();
    final events = StreamController<AccelerometerEvent>.broadcast();
    final steps = _FakeAccelerometerDataSource();
    final repository = _FakeActivityRecordRepository();
    final session = TrainingSessionController(repository);
    final voice = _FakeVoiceAnnouncer();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StepCounterWidget(
            session: session,
            stepDataSource: steps,
            activityDetector: PhysicalActivityDetectionService(
              accelerometerStream: (_) => events.stream,
            ),
            voiceAnnouncer: voice,
            showRunnerAvatar: false,
          ),
        ),
      ),
    );

    expect(voice.isInitialized, isTrue);
    await tester.tap(find.text('Iniciar'));
    await tester.pumpAndSettle();
    for (var index = 0; index < 12; index++) {
      events.add(_event(z: 10.2));
    }
    await tester.pump();
    expect(voice.announcedActivities, isEmpty);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1400)),
    );
    events.add(_event(z: 10.2));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(voice.announcedActivities, [ActivityType.walking]);
    expect(elapsed.elapsed, lessThan(const Duration(seconds: 3)));
    expect(repository.createdRecords, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
    await events.close();
  });

  testWidgets(
    'stopping GPS adds route data without inserting a second record',
    (tester) async {
      final gps = _FakeGpsDataSource();
      final repository = _FakeActivityRecordRepository();
      final session = TrainingSessionController(repository);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RouteMapWidget(session: session, dataSource: gps),
          ),
        ),
      );

      await tester.tap(find.text('Iniciar'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      expect(find.text('Detener'), findsOneWidget);

      final startTime = DateTime.now();
      gps.emit(
        LocationPoint(
          latitude: 19.4326,
          longitude: -99.1332,
          accuracy: 30,
          timestamp: startTime,
        ),
      );
      gps.emit(
        LocationPoint(
          latitude: 19.4326,
          longitude: -99.1332,
          timestamp: startTime.add(const Duration(seconds: 1)),
        ),
      );
      gps.emit(
        LocationPoint(
          latitude: 19.432605,
          longitude: -99.1332,
          timestamp: startTime.add(const Duration(seconds: 2)),
        ),
      );
      gps.emit(
        LocationPoint(
          latitude: 19.4336,
          longitude: -99.1332,
          timestamp: startTime.add(const Duration(seconds: 3)),
        ),
      );
      gps.emit(
        LocationPoint(
          latitude: 19.4328,
          longitude: -99.133,
          timestamp: startTime.add(const Duration(seconds: 5)),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Detener'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();

      expect(repository.createdRecords, isEmpty);
      expect(session.routePoints, hasLength(2));
      final record = await session.saveTraining();
      expect(repository.createdRecords, hasLength(1));
      expect(record.stepCount, 0);
      expect(record.routePoints, hasLength(2));
      expect(record.distanceMeters, greaterThan(20));

      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
      await gps.close();
    },
  );

  testWidgets('history renders a route thumbnail for records with GPS points', (
    tester,
  ) async {
    final repository = _FakeActivityRecordRepository(
      history: [
        ActivityRecord(
          activityType: ActivityType.walking,
          stepCount: 0,
          distanceMeters: 80,
          calories: 5,
          durationSeconds: 30,
          hadFallAlert: false,
          createdAt: DateTime.now(),
          routePoints: [
            LocationPoint(
              latitude: 19.4326,
              longitude: -99.1332,
              timestamp: DateTime.now(),
            ),
            LocationPoint(
              latitude: 19.433,
              longitude: -99.133,
              timestamp: DateTime.now(),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: ActivityHistoryPage(repository: repository)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is RoutePainter,
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Caminata'));
    await tester.pumpAndSettle();

    expect(find.text('DETALLE'), findsOneWidget);
    expect(find.text('DETALLE DEL ENTRENAMIENTO'), findsNothing);
    expect(find.text('Resumen de actividad'), findsOneWidget);
    expect(find.text('Velocidad promedio'), findsOneWidget);
    expect(find.text('9.6 km/h'), findsOneWidget);
    expect(find.text('Ruta GPS'), findsOneWidget);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is RoutePainter,
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Editar entrenamiento'), findsOneWidget);
    expect(find.text('Guardar cambios'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Notas y observaciones'), findsOneWidget);
    final fallSwitch = tester.widget<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect(fallSwitch.activeThumbColor, Colors.white);
    final runningChip = find.ancestor(
      of: find.text('Corriendo'),
      matching: find.byType(ChoiceChip),
    );
    expect(tester.widget<ChoiceChip>(runningChip).selected, isFalse);
    await tester.tap(find.text('Corriendo'));
    await tester.pumpAndSettle();
    expect(find.text('Corriendo'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(runningChip).selected, isTrue);
    expect(
      tester.widget<ChoiceChip>(runningChip).selectedColor,
      AppColors.rose,
    );
    await tester.ensureVisible(find.text('Cancelar'));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repository.createdRecords, isEmpty);

    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Corriendo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(2), '120');
    await tester.ensureVisible(find.text('Guardar cambios'));
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    expect(repository.updatedRecords, hasLength(1));
    expect(repository.updatedRecords.single.distanceMeters, 120);
    expect(repository.updatedRecords.single.activityType, ActivityType.running);
  });

  testWidgets('fall alert wraps within a narrow history card', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeActivityRecordRepository(
      history: [
        ActivityRecord(
          activityType: ActivityType.walking,
          stepCount: 12,
          distanceMeters: 80,
          calories: 5,
          durationSeconds: 30,
          hadFallAlert: true,
          createdAt: DateTime.now(),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: ActivityHistoryPage(repository: repository)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Se registró una alerta de posible caída'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _FakeAccelerometerDataSource implements AccelerometerDataSource {
  final StreamController<StepData> _steps =
      StreamController<StepData>.broadcast();

  @override
  Stream<StepData> get stepStream => _steps.stream;

  void emit(StepData data) => _steps.add(data);

  @override
  Future<void> startCounting() async {}

  @override
  Future<void> stopCounting() async {}

  @override
  Future<void> dispose() => _steps.close();
}

class _FakeGpsDataSource implements GpsDataSource {
  final StreamController<LocationPoint> _points =
      StreamController<LocationPoint>.broadcast();

  @override
  Stream<LocationPoint> get locationStream => _points.stream;

  void emit(LocationPoint point) => _points.add(point);

  Future<void> close() => _points.close();

  @override
  Future<LocationPoint?> getCurrentLocation() async => null;

  @override
  Future<bool> isGpsEnabled() async => true;

  @override
  Future<bool> requestPermissions() async => true;
}

class _FakeActivityRecordRepository implements ActivityRecordRepository {
  _FakeActivityRecordRepository({List<ActivityRecord> history = const []})
    : history = List.of(history);

  final List<ActivityRecord> createdRecords = [];
  final List<ActivityRecord> updatedRecords = [];
  final List<ActivityRecord> history;

  @override
  Future<ActivityRecord> createRecord(ActivityRecord record) async {
    createdRecords.add(record);
    history.add(record);
    return record;
  }

  @override
  Future<void> deleteRecord(int id) async {}

  @override
  Future<List<ActivityRecord>> listHistory({int limit = 100}) async => history;

  @override
  Future<ActivityRecord> updateRecord(ActivityRecord record) async {
    updatedRecords.add(record);
    return record;
  }
}

class _FakeVoiceAnnouncer implements ActivityVoiceAnnouncer {
  final List<ActivityType> announcedActivities = [];
  bool isInitialized = false;

  @override
  Future<void> initialize() async {
    isInitialized = true;
  }

  @override
  Future<void> announceActivityChange(ActivityType activity) async {
    announcedActivities.add(activity);
  }

  @override
  Future<void> announceFallAlert() async {}

  @override
  Future<void> stop() async {}
}

AccelerometerEvent _event({required double z}) =>
    AccelerometerEvent(0, 0, z, DateTime.now());
