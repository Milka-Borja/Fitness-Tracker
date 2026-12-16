import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/activity_record.dart';
import '../../domain/repositories/activity_record_repository.dart';

class SupabaseActivityRecordRepository implements ActivityRecordRepository {
  SupabaseActivityRecordRepository(this._client);

  static const String _table = 'activity_records';

  final SupabaseClient _client;

  @override
  Future<ActivityRecord> createRecord(ActivityRecord record) {
    return _run(() async {
      final userId = _requireUserId();
      final payload = record.toJson()
        ..remove('id')
        ..['user_id'] = userId;
      final json = await _client.from(_table).insert(payload).select().single();
      return ActivityRecord.fromJson(json);
    });
  }

  @override
  Future<List<ActivityRecord>> listHistory({int limit = 100}) {
    if (limit <= 0) {
      throw const ActivityHistoryException(
        'El límite debe ser mayor que cero.',
      );
    }
    return _run(() async {
      final userId = _requireUserId();
      final rows = await _client
          .from(_table)
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(limit);
      return rows.map(ActivityRecord.fromJson).toList(growable: false);
    });
  }

  @override
  Future<ActivityRecord> updateRecord(ActivityRecord record) {
    return _run(() async {
      final id = record.id;
      if (id == null) {
        throw const ActivityHistoryException(
          'No se puede actualizar un registro sin identificador.',
        );
      }

      final userId = _requireUserId();
      final payload = record.toJson()
        ..remove('id')
        ..remove('created_at');
      final json = await _client
          .from(_table)
          .update(payload)
          .eq('id', id)
          .eq('user_id', userId)
          .select()
          .single();
      return ActivityRecord.fromJson(json);
    });
  }

  @override
  Future<void> deleteRecord(int id) {
    return _run(() async {
      final userId = _requireUserId();
      final deleted = await _client
          .from(_table)
          .delete()
          .eq('id', id)
          .eq('user_id', userId)
          .select('id')
          .maybeSingle();
      if (deleted == null) {
        throw const ActivityHistoryException(
          'El registro no existe o no tienes permiso para eliminarlo.',
        );
      }
    });
  }

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const ActivityHistoryException(
        'Inicia sesión para acceder a tu historial.',
      );
    }
    return userId;
  }

  Future<void> _ensureValidSession() async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw const ActivityHistoryException(
        'Inicia sesión para acceder a tu historial.',
      );
    }
    if (session.isExpired) {
      await _refreshSession();
    }
  }

  Future<void> _refreshSession() async {
    try {
      await _client.auth.refreshSession();
    } on AuthException {
      await _client.auth.signInAnonymously();
    }
  }

  bool _isJwtExpiredError(PostgrestException error) {
    return error.code == 'PGRST303' ||
        error.message.toLowerCase().contains('jwt expired');
  }

  Future<T> _run<T>(Future<T> Function() operation) async {
    var retriedAfterJwtRefresh = false;
    while (true) {
      try {
        await _ensureValidSession();
        return await operation();
      } on ActivityHistoryException {
        rethrow;
      } on PostgrestException catch (error) {
        if (!retriedAfterJwtRefresh && _isJwtExpiredError(error)) {
          retriedAfterJwtRefresh = true;
          await _refreshSession();
          continue;
        }
        if (error.code == '42501') {
          throw ActivityHistoryException(
            'Supabase denegó el acceso. Comprueba las políticas RLS.',
          );
        }
        if (error.code == 'PGRST205' || error.code == '42P01') {
          throw const ActivityHistoryException(
            'No existe la tabla activity_records. Aplica la migración de Supabase.',
          );
        }
        throw ActivityHistoryException(error.message);
      } on AuthException catch (error) {
        throw ActivityHistoryException(
          'La sesión de Supabase no es válida: ${error.message}',
        );
      } on SocketException {
        throw const ActivityHistoryException(
          'No hay conexión de red. Comprueba Internet e inténtalo de nuevo.',
        );
      } on TimeoutException {
        throw const ActivityHistoryException(
          'La solicitud tardó demasiado. Inténtalo de nuevo.',
        );
      } on FormatException catch (error) {
        throw ActivityHistoryException(
          'Supabase devolvió un registro inválido: ${error.message}',
        );
      }
    }
  }
}
