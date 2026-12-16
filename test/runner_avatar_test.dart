import 'package:fitness_tracker/features/auth/domain/entities/step_data.dart';
import 'package:fitness_tracker/features/steps/presentation/widgets/runner_avatar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps activity and fall detection to runner states', () {
    expect(
      runnerStateForActivity(ActivityType.stationary, fallDetected: false),
      RunnerState.idle,
    );
    expect(
      runnerStateForActivity(ActivityType.walking, fallDetected: false),
      RunnerState.walk,
    );
    expect(
      runnerStateForActivity(ActivityType.running, fallDetected: false),
      RunnerState.run,
    );
    expect(
      runnerStateForActivity(ActivityType.running, fallDetected: true),
      RunnerState.fall,
    );
  });

  test('orders state machine inputs so target boolean is enabled first', () {
    expect(
      runnerStateMachineInputs(RunnerState.walk),
      const [
        (name: 'isWalking', value: true),
        (name: 'isRunning', value: false),
        (name: 'isFallen', value: false),
      ],
    );
    expect(
      runnerStateMachineInputs(RunnerState.run),
      const [
        (name: 'isRunning', value: true),
        (name: 'isWalking', value: false),
        (name: 'isFallen', value: false),
      ],
    );
    expect(
      runnerStateMachineInputs(RunnerState.fall),
      const [
        (name: 'isFallen', value: true),
        (name: 'isRunning', value: false),
        (name: 'isWalking', value: false),
      ],
    );
    expect(
      runnerStateMachineInputs(RunnerState.idle),
      const [
        (name: 'isFallen', value: false),
        (name: 'isRunning', value: false),
        (name: 'isWalking', value: false),
      ],
    );
  });
}
