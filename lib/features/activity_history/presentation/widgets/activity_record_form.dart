import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/fitness_components.dart';
import '../../../auth/domain/entities/step_data.dart';
import '../../domain/entities/activity_record.dart';

class ActivityRecordForm extends StatefulWidget {
  const ActivityRecordForm({required this.initialRecord, super.key});

  final ActivityRecord initialRecord;

  @override
  State<ActivityRecordForm> createState() => _ActivityRecordFormState();
}

class _ActivityRecordFormState extends State<ActivityRecordForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _stepsController;
  late final TextEditingController _distanceController;
  late final TextEditingController _caloriesController;
  late final TextEditingController _durationController;
  late final TextEditingController _notesController;
  late ActivityType _activityType;
  late bool _hadFallAlert;

  @override
  void initState() {
    super.initState();
    final record = widget.initialRecord;
    _stepsController = TextEditingController(text: record.stepCount.toString());
    _distanceController = TextEditingController(
      text: record.distanceMeters.toStringAsFixed(0),
    );
    _caloriesController = TextEditingController(
      text: record.calories.toStringAsFixed(0),
    );
    _durationController = TextEditingController(
      text: record.durationSeconds.toString(),
    );
    _notesController = TextEditingController(text: record.notes ?? '');
    _activityType = record.activityType;
    _hadFallAlert = record.hadFallAlert;
  }

  @override
  void dispose() {
    _stepsController.dispose();
    _distanceController.dispose();
    _caloriesController.dispose();
    _durationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final original = widget.initialRecord;
    Navigator.of(context).pop(
      ActivityRecord(
        id: original.id,
        activityType: _activityType,
        stepCount: int.parse(_stepsController.text),
        distanceMeters: double.parse(_distanceController.text),
        calories: double.parse(_caloriesController.text),
        durationSeconds: int.parse(_durationController.text),
        hadFallAlert: _hadFallAlert,
        createdAt: original.createdAt,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        routePoints: original.routePoints,
      ),
    );
  }

  String? _validateNumber(String? value, {required bool integer}) {
    final parsed = integer
        ? int.tryParse(value ?? '')
        : double.tryParse(value ?? '');
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      return 'Ingresa un valor válido (0 o más).';
    }
    return null;
  }

  Widget _numberField(
    TextEditingController controller,
    String label, {
    required bool integer,
  }) {
    final updatesSpeed =
        controller == _distanceController || controller == _durationController;
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: !integer),
      onChanged: updatesSpeed ? (_) => setState(() {}) : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(_metricIcon(label)),
      ),
      validator: (value) => _validateNumber(value, integer: integer),
    );
  }

  IconData _metricIcon(String label) {
    if (label == 'Pasos') return Icons.directions_walk_rounded;
    if (label.startsWith('Distancia')) return Icons.straighten_rounded;
    if (label.startsWith('Duración')) return Icons.timer_rounded;
    return Icons.local_fire_department_rounded;
  }

  double get _averageSpeedKmh {
    final distanceMeters = double.tryParse(_distanceController.text) ?? 0;
    final durationSeconds = int.tryParse(_durationController.text) ?? 0;
    if (durationSeconds == 0) return 0;
    return distanceMeters / durationSeconds * 3.6;
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }

  Widget _activityChoiceChip({
    required String label,
    required ActivityType type,
    required IconData icon,
    required Color accent,
  }) {
    final selected = _activityType == type;
    return ChoiceChip(
      label: Text(label),
      avatar: Icon(
        icon,
        size: 18,
        color: selected ? AppColors.background : accent,
      ),
      selected: selected,
      selectedColor: accent,
      backgroundColor: AppColors.surfaceVariant,
      side: BorderSide(
        color: selected ? accent : AppColors.border,
        width: selected ? 1.5 : 1,
      ),
      labelStyle: TextStyle(
        color: selected ? AppColors.background : AppColors.secondary,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
      ),
      showCheckmark: false,
      onSelected: (_) => setState(() => _activityType = type),
    );
  }

  Widget _buildActivityCard() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Actividad', 'Tipo y observaciones de la sesión'),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _activityChoiceChip(
                label: 'Quieto',
                type: ActivityType.stationary,
                icon: Icons.self_improvement_rounded,
                accent: AppColors.solar,
              ),
              _activityChoiceChip(
                label: 'Caminando',
                type: ActivityType.walking,
                icon: Icons.directions_walk_rounded,
                accent: AppColors.primary,
              ),
              _activityChoiceChip(
                label: 'Corriendo',
                type: ActivityType.running,
                icon: Icons.directions_run_rounded,
                accent: AppColors.rose,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                Icons.sticky_note_2_outlined,
                size: 19,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                'Notas y observaciones',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _notesController,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(alignLabelWithHint: true),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsCard() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Métricas', 'Ajusta los valores registrados'),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 600 ? 2 : 1;
              const spacing = 16.0;
              final fieldWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              final fields = [
                _numberField(_stepsController, 'Pasos', integer: true),
                _numberField(
                  _distanceController,
                  'Distancia (m)',
                  integer: false,
                ),
                _numberField(
                  _durationController,
                  'Duración (segundos)',
                  integer: true,
                ),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Velocidad promedio',
                    helperText: 'Calculada con distancia y duración',
                    prefixIcon: Icon(Icons.speed_rounded),
                  ),
                  child: Text('${_averageSpeedKmh.toStringAsFixed(1)} km/h'),
                ),
                _numberField(
                  _caloriesController,
                  'Calorías (kcal)',
                  integer: false,
                ),
              ];

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final field in fields)
                    SizedBox(width: fieldWidth, child: field),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFallAlertCard() {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 4,
          ),
          secondary: const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.danger,
          ),
          title: const Text('Alerta de posible caída'),
          subtitle: Text(
            'Indica si se activó una alerta durante la sesión.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textMuted),
          ),
          value: _hadFallAlert,
          activeThumbColor: Colors.white,
          activeTrackColor: AppColors.primary.withValues(alpha: 0.55),
          onChanged: (value) => setState(() => _hadFallAlert = value),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Editar entrenamiento'),
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(18, 8, 18, keyboardInset + 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildActivityCard(),
                const SizedBox(height: 14),
                _buildMetricsCard(),
                const SizedBox(height: 14),
                _buildFallAlertCard(),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          foregroundColor: AppColors.textMuted,
                          side: const BorderSide(color: AppColors.border),
                        ),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _save,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.background,
                        ),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Guardar cambios'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
