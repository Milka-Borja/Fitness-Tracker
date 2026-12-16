import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/fitness_components.dart';
import '../../../auth/domain/entities/step_data.dart';
import '../../../tracking/domain/entities/location_point.dart' as tracking;
import '../../../tracking/presentation/widgets/route_map_widget.dart'
    show RoutePainter;
import '../../domain/entities/activity_record.dart';
import '../../domain/repositories/activity_record_repository.dart';
import '../widgets/activity_record_form.dart';

class ActivityHistoryPage extends StatefulWidget {
  const ActivityHistoryPage({required this.repository, super.key});

  final ActivityRecordRepository repository;

  @override
  State<ActivityHistoryPage> createState() => _ActivityHistoryPageState();
}

class _ActivityHistoryPageState extends State<ActivityHistoryPage> {
  List<ActivityRecord> _records = const [];
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final records = await widget.repository.listHistory();
      if (!mounted) return;
      setState(() {
        _records = records;
        _isLoading = false;
      });
    } on ActivityHistoryException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    }
  }

  Future<ActivityRecord?> _editRecord(ActivityRecord record) async {
    final editedRecord = await Navigator.of(context).push<ActivityRecord>(
      MaterialPageRoute<ActivityRecord>(
        fullscreenDialog: true,
        builder: (_) => ActivityRecordForm(initialRecord: record),
      ),
    );
    if (editedRecord == null || !mounted) return null;

    try {
      final updatedRecord = await widget.repository.updateRecord(editedRecord);
      if (!mounted) return null;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Sesión actualizada')));
      await _loadHistory();
      return updatedRecord;
    } on ActivityHistoryException catch (error) {
      if (!mounted) return null;
      _showError(error.message);
      return null;
    }
  }

  Future<bool> _deleteRecord(ActivityRecord record) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar entrenamiento'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return false;
    final id = record.id;
    if (id == null) {
      _showError('No se puede eliminar un entrenamiento sin identificador.');
      return false;
    }

    try {
      await widget.repository.deleteRecord(id);
      if (!mounted) return false;
      setState(() {
        _records = _records.where((item) => item.id != id).toList();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Entrenamiento eliminado')));
      return true;
    } on ActivityHistoryException catch (error) {
      if (!mounted) return false;
      _showError(error.message);
      return false;
    }
  }

  Future<void> _showDetails(ActivityRecord record) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _ActivityRecordDetailsPage(
          record: record,
          onEdit: _editRecord,
          onDelete: _deleteRecord,
        ),
      ),
    );
  }

  void _showError(String message) {
    setState(() => _errorMessage = message);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HISTORIAL'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null && _records.isEmpty
          ? _HistoryError(message: _errorMessage!, onRetry: _loadHistory)
          : RefreshIndicator(
              onRefresh: _loadHistory,
              child: ScreenBackground(
                child: _records.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 140),
                          Icon(
                            Icons.history_rounded,
                            size: 56,
                            color: AppColors.textMuted,
                          ),
                          SizedBox(height: 12),
                          Center(
                            child: Text(
                              'Aún no tienes entrenamientos guardados',
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _records.length,
                        itemBuilder: (context, index) => _ActivityRecordTile(
                          record: _records[index],
                          onTap: () => _showDetails(_records[index]),
                        ),
                      ),
              ),
            ),
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: AppColors.danger,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRecordTile extends StatelessWidget {
  const _ActivityRecordTile({required this.record, required this.onTap});

  final ActivityRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(record.createdAt);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(record.createdAt),
    );

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _DateBadge(date: date, time: time),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _activityLabel(record.activityType),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Ver detalles',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetricPill(
                    icon: Icons.directions_walk_rounded,
                    label: 'Pasos',
                    value: _formatInteger(record.stepCount),
                    color: AppColors.primary,
                    background: AppColors.mintSurface,
                  ),
                  _MetricPill(
                    icon: Icons.straighten_rounded,
                    label: 'Distancia',
                    value: _formatDistance(record.distanceMeters),
                    color: AppColors.sky,
                    background: AppColors.skySurface,
                  ),
                  _MetricPill(
                    icon: Icons.timer_rounded,
                    label: 'Tiempo',
                    value: _formatDuration(record.durationSeconds),
                    color: AppColors.solar,
                    background: AppColors.solarSurface,
                  ),
                  _MetricPill(
                    icon: Icons.speed_rounded,
                    label: 'Promedio',
                    value:
                        '${_averageSpeedKmh(record).toStringAsFixed(1)} km/h',
                    color: AppColors.rose,
                    background: AppColors.roseSurface,
                  ),
                  _MetricPill(
                    icon: Icons.local_fire_department_rounded,
                    label: 'Calorías',
                    value: '${record.calories.toStringAsFixed(0)} kcal',
                    color: AppColors.magenta,
                    background: AppColors.lilacSurface,
                  ),
                ],
              ),
              if (record.hadFallAlert) ...[
                const SizedBox(height: 12),
                const _FallAlertBadge(),
              ],
              if (record.routePoints.isNotEmpty) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 112,
                    child: CustomPaint(
                      painter: RoutePainter(
                        route: tracking.Route(points: record.routePoints),
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityRecordDetailsPage extends StatefulWidget {
  const _ActivityRecordDetailsPage({
    required this.record,
    required this.onEdit,
    required this.onDelete,
  });

  final ActivityRecord record;
  final Future<ActivityRecord?> Function(ActivityRecord record) onEdit;
  final Future<bool> Function(ActivityRecord record) onDelete;

  @override
  State<_ActivityRecordDetailsPage> createState() =>
      _ActivityRecordDetailsPageState();
}

class _ActivityRecordDetailsPageState
    extends State<_ActivityRecordDetailsPage> {
  late ActivityRecord _record = widget.record;
  bool _isBusy = false;

  Future<void> _edit() async {
    setState(() => _isBusy = true);
    try {
      final updated = await widget.onEdit(_record);
      if (updated != null && mounted) setState(() => _record = updated);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _delete() async {
    setState(() => _isBusy = true);
    try {
      final deleted = await widget.onDelete(_record);
      if (deleted && mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(_record.createdAt);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(_record.createdAt),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('DETALLE')),
      body: ScreenBackground(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _activityLabel(_record.activityType),
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(color: AppColors.secondary),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$date · $time',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Resumen de actividad',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _DetailMetric(
                            icon: Icons.directions_walk_rounded,
                            label: 'Pasos',
                            value: _formatInteger(_record.stepCount),
                            color: AppColors.primary,
                            background: AppColors.mintSurface,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DetailMetric(
                            icon: Icons.straighten_rounded,
                            label: 'Distancia',
                            value: _formatDistance(_record.distanceMeters),
                            color: AppColors.sky,
                            background: AppColors.skySurface,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DetailMetric(
                            icon: Icons.timer_rounded,
                            label: 'Duración',
                            value: _formatDuration(_record.durationSeconds),
                            color: AppColors.solar,
                            background: AppColors.solarSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _DetailMetric(
                            icon: Icons.speed_rounded,
                            label: 'Velocidad promedio',
                            value:
                                '${_averageSpeedKmh(_record).toStringAsFixed(1)} km/h',
                            color: AppColors.rose,
                            background: AppColors.roseSurface,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DetailMetric(
                            icon: Icons.local_fire_department_rounded,
                            label: 'Calorías',
                            value:
                                '${_record.calories.toStringAsFixed(0)} kcal',
                            color: AppColors.magenta,
                            background: AppColors.lilacSurface,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_record.hadFallAlert) ...[
                  const SizedBox(height: 16),
                  const _FallAlertBadge(expanded: true),
                ],
                if (_record.notes?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 16),
                  _DetailSection(
                    title: 'Notas',
                    icon: Icons.sticky_note_2_outlined,
                    child: Text(
                      _record.notes!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
                if (_record.routePoints.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text(
                    'Ruta GPS',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: SizedBox(
                      height: 280,
                      child: CustomPaint(
                        painter: RoutePainter(
                          route: tracking.Route(points: _record.routePoints),
                        ),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isBusy ? null : _delete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Eliminar'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isBusy ? null : _edit,
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Editar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date, required this.time});

  final String date;
  final String time;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.solarSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              date,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: AppColors.solar, fontSize: 11),
            ),
            Text(
              time,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.solar,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Text(
            '$value $label',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.secondary,
              fontSize: 11,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailMetric extends StatelessWidget {
  const _DetailMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: color, fontSize: 11),
          ),
          Divider(height: 1, color: color.withValues(alpha: 0.25)),
          Icon(icon, color: color, size: 30),
          Text(
            value,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 19),
              const SizedBox(width: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _FallAlertBadge extends StatelessWidget {
  const _FallAlertBadge({this.expanded = false});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: expanded ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.dangerSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: AppColors.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Se registró una alerta de posible caída',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

String _activityLabel(ActivityType activity) {
  return switch (activity) {
    ActivityType.stationary => 'En reposo',
    ActivityType.walking => 'Caminata',
    ActivityType.running => 'Carrera',
  };
}

String _formatInteger(int value) => value.toString();

String _formatDistance(double meters) {
  if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(2)} km';
  return '${meters.toStringAsFixed(0)} m';
}

String _formatDuration(int seconds) {
  final duration = Duration(seconds: seconds);
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final remainingSeconds = duration.inSeconds.remainder(60);
  if (hours > 0) {
    return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remainingSeconds.toString().padLeft(2, '0')}';
}

double _averageSpeedKmh(ActivityRecord record) {
  if (record.durationSeconds <= 0) return 0;
  return record.distanceMeters / record.durationSeconds * 3.6;
}
