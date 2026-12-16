import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfiguration {
  SupabaseConfiguration._();

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  static Future<void> initialize() async {
    if (url.isEmpty && publishableKey.isEmpty) return;
    if (!isConfigured) {
      throw StateError('Configura SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY.');
    }

    await Supabase.initialize(url: url, publishableKey: publishableKey);
  }
}
