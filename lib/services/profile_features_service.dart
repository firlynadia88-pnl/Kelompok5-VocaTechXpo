import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileFeaturesService {
  ProfileFeaturesService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Pengguna belum login.');
    return id;
  }

  Future<List<Map<String, dynamic>>> fetchFavorites() async {
    final rows = await _client
        .from('profile_favorites')
        .select('id, event_id, created_at, booth_events(*)')
        .eq('user_id', _userId)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<bool> isFavorite(String eventId) async {
    final row = await _client
        .from('profile_favorites')
        .select('id')
        .eq('user_id', _userId)
        .eq('event_id', eventId)
        .maybeSingle();
    return row != null;
  }

  Future<void> addFavorite(String eventId) async {
    await _client.from('profile_favorites').upsert(
      {'user_id': _userId, 'event_id': eventId},
      onConflict: 'user_id,event_id',
    );
  }

  Future<void> removeFavorite(String eventId) async {
    await _client
        .from('profile_favorites')
        .delete()
        .eq('user_id', _userId)
        .eq('event_id', eventId);
  }

  Future<void> recordRecentlyViewed(String eventId) async {
    await _client.from('profile_recently_viewed').upsert(
      {
        'user_id': _userId,
        'event_id': eventId,
        'viewed_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'user_id,event_id',
    );
  }

  Future<List<Map<String, dynamic>>> fetchRecentlyViewed({int limit = 30}) async {
    final rows = await _client
        .from('profile_recently_viewed')
        .select('id, event_id, viewed_at, booth_events(*)')
        .eq('user_id', _userId)
        .order('viewed_at', ascending: false)
        .limit(limit);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> fetchWallet() async {
    final row = await _client
        .from('profile_wallets')
        .select('coin_balance')
        .eq('user_id', _userId)
        .maybeSingle();
    return row ?? {'coin_balance': 0};
  }

  Future<List<Map<String, dynamic>>> fetchVouchers() async {
    final rows = await _client
        .from('profile_vouchers')
        .select('id, voucher_code, title, description, status, expires_at')
        .eq('user_id', _userId)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Koin tidak boleh ditambah dari aplikasi client secara langsung.
  /// Mutasi saldo harus dilakukan lewat RPC/Edge Function tepercaya.
}
