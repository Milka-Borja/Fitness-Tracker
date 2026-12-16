import 'package:flutter_tts/flutter_tts.dart';

import '../../../auth/domain/entities/step_data.dart';

abstract interface class ActivityVoiceAnnouncer {
  Future<void> initialize();
  Future<void> announceActivityChange(ActivityType activity);
  Future<void> announceFallAlert();
  Future<void> stop();
}

class VoiceAlertService implements ActivityVoiceAnnouncer {
  VoiceAlertService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  Future<void>? _configuration;
  int _requestGeneration = 0;
  bool _isConfigured = false;
  bool _isStopped = false;

  @override
  Future<void> initialize() {
    if (_isConfigured) return Future<void>.value();
    return _configuration ??= _configure().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      _configuration = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  @override
  Future<void> announceActivityChange(ActivityType activity) {
    final message = switch (activity) {
      ActivityType.walking => 'Estás caminando',
      ActivityType.running => 'Estás corriendo',
      ActivityType.stationary => 'Estás quieto',
    };
    return _speak(message);
  }

  @override
  Future<void> announceFallAlert() {
    return _speak('Se detectó una posible caída, ¿estás bien?');
  }

  @override
  Future<void> stop() async {
    _isStopped = true;
    _requestGeneration++;
    await _tts.stop();
  }

  Future<void> _speak(String message) async {
    if (_isStopped) {
      throw StateError('El servicio de voz ya fue detenido.');
    }

    final generation = ++_requestGeneration;
    await initialize();
    if (_isStopped || generation != _requestGeneration) return;
    await _tts.stop();
    if (_isStopped || generation != _requestGeneration) return;
    await _tts.speak(message);
  }

  Future<void> _configure() async {
    if (_isConfigured) return;

    final rawLanguages = await _tts.getLanguages;
    final languages = rawLanguages is List
        ? rawLanguages.whereType<String>().toList()
        : <String>[];
    final spanishLanguage = _selectSpanishLanguage(languages);
    if (spanishLanguage == null) {
      throw StateError(
        'El motor de voz no tiene un idioma español disponible.',
      );
    }

    await _tts.setLanguage(spanishLanguage);
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.awaitSpeakCompletion(true);
    _isConfigured = true;
  }

  String? _selectSpanishLanguage(List<String> availableLanguages) {
    String normalize(String language) =>
        language.replaceAll('_', '-').toLowerCase();

    for (final preferred in ['es-es', 'es-mx', 'es-419']) {
      for (final available in availableLanguages) {
        if (normalize(available) == preferred) return available;
      }
    }

    for (final available in availableLanguages) {
      final normalized = normalize(available);
      if (normalized == 'es' || normalized.startsWith('es-')) {
        return available;
      }
    }
    return null;
  }
}
