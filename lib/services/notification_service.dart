import 'package:supabase_flutter/supabase_flutter.dart';

/// Membaca notifikasi realtime milik pengguna yang sedang login.
/// Pembuatan notifikasi dilakukan oleh proses bisnis/trigger database.
class NotificationService {
  NotificationService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String? get _userId => _client.auth.currentUser?.id;

  bool _isRead(dynamic value) =>
      value == true || value?.toString().toLowerCase() == 'true';

  Stream<List<Map<String, dynamic>>> _userNotificationStream(String userId) {
    return _client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('recipient_id', userId)
        .order('created_at', ascending: false)
        .map((rows) => rows
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false));
  }

  /// Stream notifikasi terbaru. Gunakan limit: null untuk mengambil semuanya.
  Stream<List<Map<String, dynamic>>> watchNotifications({int? limit = 100}) {
    final userId = _userId;
    if (userId == null) {
      return Stream<List<Map<String, dynamic>>>.value(
        <Map<String, dynamic>>[],
      );
    }

    return _userNotificationStream(userId).map((rows) {
      if (limit == null) return rows;
      if (limit <= 0) return <Map<String, dynamic>>[];
      return rows.take(limit).toList(growable: false);
    });
  }

  /// Menghitung seluruh notifikasi belum dibaca, tidak dibatasi 100 baris.
  Stream<int> watchUnreadCount() {
    final userId = _userId;
    if (userId == null) return Stream<int>.value(0);

    return _userNotificationStream(userId)
        .map((rows) => rows.where((row) => !_isRead(row['is_read'])).length)
        .distinct();
  }

  /// Menandai satu notifikasi milik pengguna aktif sebagai sudah dibaca.
  Future<void> markAsRead(String notificationId) async {
    final userId = _userId;
    if (userId == null) {
      throw StateError('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    final id = notificationId.trim();
    if (id.isEmpty) throw ArgumentError('ID notifikasi tidak boleh kosong.');

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id)
        .eq('recipient_id', userId);
  }

  /// Menandai semua notifikasi belum dibaca milik pengguna aktif.
  Future<void> markAllAsRead() async {
    final userId = _userId;
    if (userId == null) {
      throw StateError('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('recipient_id', userId)
        .eq('is_read', false);
  }
}
