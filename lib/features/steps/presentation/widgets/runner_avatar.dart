import 'dart:async';

import 'package:dotlottie_flutter/dotlottie_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/domain/entities/step_data.dart';

enum RunnerState { idle, walk, run, fall }

RunnerState runnerStateForActivity(
  ActivityType? activityType, {
  required bool fallDetected,
}) {
  if (fallDetected) return RunnerState.fall;

  return switch (activityType) {
    ActivityType.running => RunnerState.run,
    ActivityType.walking => RunnerState.walk,
    ActivityType.stationary || null => RunnerState.idle,
  };
}

List<({String name, bool value})> runnerStateMachineInputs(RunnerState state) {
  return switch (state) {
    RunnerState.idle => const [
      (name: 'isFallen', value: false),
      (name: 'isRunning', value: false),
      (name: 'isWalking', value: false),
    ],
    RunnerState.walk => const [
      (name: 'isWalking', value: true),
      (name: 'isRunning', value: false),
      (name: 'isFallen', value: false),
    ],
    RunnerState.run => const [
      (name: 'isRunning', value: true),
      (name: 'isWalking', value: false),
      (name: 'isFallen', value: false),
    ],
    RunnerState.fall => const [
      (name: 'isFallen', value: true),
      (name: 'isRunning', value: false),
      (name: 'isWalking', value: false),
    ],
  };
}

class RunnerAvatar extends StatefulWidget {
  const RunnerAvatar({
    required this.state,
    this.size,
    this.assetPath = 'Remix of Untitled file.lottie',
    this.stateMachineId = 'Runner State Machine',
    super.key,
  });

  final RunnerState state;
  final double? size;
  final String assetPath;
  final String stateMachineId;

  @override
  State<RunnerAvatar> createState() => _RunnerAvatarState();
}

class _RunnerAvatarState extends State<RunnerAvatar> {
  DotLottieViewController? _controller;
  bool _machineReady = false;
  bool _isApplyingState = false;
  RunnerState? _pendingState;

  @override
  void didUpdateWidget(covariant RunnerAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      unawaited(_applyState(widget.state));
    }
  }

  Future<void> _initStateMachine() async {
    final controller = _controller;
    if (controller == null || !mounted) return;

    final loaded = await controller.stateMachineLoad(widget.stateMachineId);
    if (!mounted) return;
    if (loaded != true) {
      debugPrint(
        'No se pudo cargar la máquina de estados "${widget.stateMachineId}".',
      );
      return;
    }

    final started = await controller.stateMachineStart();
    if (!mounted) return;
    if (started != true) {
      debugPrint(
        'No se pudo iniciar la máquina de estados "${widget.stateMachineId}".',
      );
      return;
    }

    _machineReady = true;
    await _applyState(_pendingState ?? widget.state);
  }

  Future<void> _applyState(RunnerState state) async {
    _pendingState = state;
    if (_isApplyingState || !_machineReady) return;

    _isApplyingState = true;
    try {
      while (_pendingState != null) {
        final pendingState = _pendingState!;
        _pendingState = null;
        await _setMachineState(pendingState);
      }
    } finally {
      _isApplyingState = false;
    }
  }

  Future<void> _setMachineState(RunnerState state) async {
    final controller = _controller;
    if (controller == null || !mounted) return;

    for (final input in runnerStateMachineInputs(state)) {
      await _setBooleanInput(controller, input.name, input.value);
    }
  }

  Future<void> _setBooleanInput(
    DotLottieViewController controller,
    String input,
    bool value,
  ) async {
    final updated = await controller.stateMachineSetBooleanInput(input, value);
    if (updated != true && mounted) {
      debugPrint('No se pudo actualizar "$input" en la máquina de estados.');
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      unawaited(
        controller.stateMachineStop().then<void>(
          (_) {},
          onError: (Object error, StackTrace stackTrace) {
            debugPrint(
              'No se pudo detener la máquina de estados: '
              '$error\n$stackTrace',
            );
          },
        ),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = DotLottieView(
      sourceType: 'asset',
      source: widget.assetPath,
      fit: BoxFit.contain,
      autoplay: false,
      loop: false,
      onViewCreated: (controller) {
        _controller = controller;
      },
      onLoad: () {
        unawaited(_initStateMachine());
      },
      onLoadError: () {
        debugPrint('No se pudo cargar el archivo "${widget.assetPath}".');
      },
    );

    if (widget.size != null) {
      return SizedBox.square(dimension: widget.size, child: view);
    }
    return view;
  }
}
