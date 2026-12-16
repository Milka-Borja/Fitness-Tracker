import 'package:flutter_test/flutter_test.dart';

import 'package:fitness_tracker/main.dart';

void main() {
  testWidgets('shows setup instructions when Supabase is not configured', (
    tester,
  ) async {
    await tester.pumpWidget(const FitnessApp());

    expect(find.text('Configura Supabase para continuar'), findsOneWidget);
  });
}
