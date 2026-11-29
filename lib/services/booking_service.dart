import 'package:supabase_flutter/supabase_flutter.dart';

/// Service untuk membuat, membaca, dan memperbarui pemesanan booth/kursi.
///
/// Pastikan kolom `organizer_id` pada `event_bookings` berisi UUID user
/// Organizer (auth.users.id), sama dengan `booth_events.owner_id`.
class BookingService {
  BookingService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String table = 'event_bookings';
  static const String eventsTable = 'booth_events';

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }
    return id;
  }

  Map<String, dynamic> _toMap(dynamic row) {
    return Map<String, dynamic>.from(row as Map);
  }

  List<Map<String, dynamic>> _toMapList(dynamic rows) {
    return (rows as List).map(_toMap).toList();
  }

  /// Mengambil semua pemesanan untuk satu event.
  Future<List<Map<String, dynamic>>> fetchEventBookings(
    String eventId,
  ) async {
    final normalizedEventId = eventId.trim();
    if (normalizedEventId.isEmpty) {
      throw Exception('ID event tidak boleh kosong.');
    }

    final rows = await _client
        .from(table)
        .select(
          'id,event_id,client_id,organizer_id,item_code,item_type,'
          'booking_status,payment_status,amount,client_name,client_email,'
          'payment_method,payment_note,created_at,approved_at,approved_by,'
          'rejection_reason',
        )
        .eq('event_id', normalizedEventId)
        .order('created_at', ascending: false);

    return _toMapList(rows);
  }

  /// Membuat pemesanan baru dengan status awal pending.
  Future<Map<String, dynamic>> createBooking({
    required String eventId,
    required String organizerId,
    required String itemCode,
    required String itemType,
    required int amount,
    required String clientName,
    String? clientEmail,
    String paymentMethod = 'DANA',
    String? paymentNote,
  }) async {
    final clientId = _userId;
    final normalizedEventId = eventId.trim();
    final normalizedOrganizerId = organizerId.trim();
    final normalizedItemCode = itemCode.trim();
    final normalizedClientName = clientName.trim();

    if (normalizedEventId.isEmpty || normalizedOrganizerId.isEmpty) {
      throw Exception('Data event atau Organizer tidak lengkap.');
    }
    if (normalizedItemCode.isEmpty) {
      throw Exception('Pilih posisi booth atau kursi terlebih dahulu.');
    }
    if (itemType != 'booth' && itemType != 'seat') {
      throw Exception('Jenis posisi pemesanan tidak valid.');
    }
    if (amount < 0) {
      throw Exception('Nominal pembayaran tidak valid.');
    }
    if (normalizedClientName.isEmpty) {
      throw Exception('Nama client tidak boleh kosong.');
    }

    // Pemeriksaan awal untuk memberi pesan yang ramah.
    // Unique partial index di database tetap diperlukan untuk mencegah
    // dua client memesan posisi yang sama secara bersamaan.
    final existing = await _client
        .from(table)
        .select('id,booking_status')
        .eq('event_id', normalizedEventId)
        .eq('item_code', normalizedItemCode)
        .inFilter('booking_status', ['pending', 'approved'])
        .limit(1)
        .maybeSingle();

    if (existing != null) {
      throw Exception(
        'Posisi $normalizedItemCode sedang dipesan atau sudah terjual.',
      );
    }

    try {
      final row = await _client
          .from(table)
          .insert({
            'event_id': normalizedEventId,
            'client_id': clientId,
            'organizer_id': normalizedOrganizerId,
            'item_code': normalizedItemCode,
            'item_type': itemType,
            'booking_status': 'pending',
            'payment_status': 'pending',
            'amount': amount,
            'client_name': normalizedClientName,
            'client_email': (clientEmail ?? '').trim(),
            'payment_method': paymentMethod.trim().isEmpty
                ? 'DANA'
                : paymentMethod.trim(),
            'payment_note': (paymentNote ?? '').trim(),
          })
          .select()
          .single();

      return _toMap(row);
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw Exception(
          'Maaf, posisi $normalizedItemCode baru saja dipesan pengguna lain. '
          'Silakan pilih posisi lain.',
        );
      }
      rethrow;
    }
  }

  /// Mengambil pesanan milik client yang sedang login.
  Future<List<Map<String, dynamic>>> fetchMyBookings() async {
    final rows = await _client
        .from(table)
        .select(
          '*,booth_events(event_name,event_date,location,poster_url,category)',
        )
        .eq('client_id', _userId)
        .order('created_at', ascending: false);

    return _toMapList(rows);
  }

  /// Mengambil pesanan berdasarkan organizer_id secara langsung.
  ///
  /// Ini sengaja tidak bergantung pada daftar event yang berhasil dibaca
  /// terlebih dahulu. Dengan demikian pesanan tetap ditemukan selama
  /// organizer_id pada event_bookings sama dengan UUID user yang login.
  Future<List<Map<String, dynamic>>> fetchOrganizerBookings({
    String? status,
  }) async {
    final organizerId = _userId;

    var query = _client
        .from(table)
        .select('*')
        .eq('organizer_id', organizerId);

    final normalizedStatus = status?.trim().toLowerCase();
    final dynamic rows = normalizedStatus == null ||
            normalizedStatus.isEmpty ||
            normalizedStatus == 'all'
        ? await query.order('created_at', ascending: false)
        : await query
            .eq('booking_status', normalizedStatus)
            .order('created_at', ascending: false);

    final bookings = _toMapList(rows);
    if (bookings.isEmpty) return bookings;

    // Ambil nama/detail event untuk melengkapi kartu pemesanan.
    // Jika pembacaan booth_events gagal karena policy, data booking
    // tetap dikembalikan agar tidak hilang dari halaman Organizer.
    final eventIds = bookings
        .map((booking) => (booking['event_id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final eventsById = <String, Map<String, dynamic>>{};

    if (eventIds.isNotEmpty) {
      try {
        final eventRows = await _client
            .from(eventsTable)
            .select('id,event_name,event_date,location,price,owner_id')
            .inFilter('id', eventIds);

        for (final event in _toMapList(eventRows)) {
          eventsById[event['id'].toString()] = event;
        }
      } catch (_) {
        // Detail event bersifat pelengkap; booking tetap ditampilkan.
      }
    }

    for (final booking in bookings) {
      booking['event'] = eventsById[booking['event_id'].toString()];
    }

    return bookings;
  }

  /// Menyetujui pemesanan milik Organizer yang sedang login.
  Future<void> approveBooking(String bookingId) async {
    final id = bookingId.trim();
    if (id.isEmpty) throw Exception('ID pemesanan tidak valid.');

    final updated = await _client
        .from(table)
        .update({
          // Persetujuan booth terpisah dari status pembayaran DANA.
          // payment_status hanya boleh berubah setelah webhook DANA terverifikasi.
          'booking_status': 'approved',
          'approved_at': DateTime.now().toUtc().toIso8601String(),
          'approved_by': _userId,
          'rejection_reason': null,
        })
        .eq('id', id)
        .eq('organizer_id', _userId)
        .eq('booking_status', 'pending')
        .select('id');

    if ((updated as List).isEmpty) {
      throw Exception(
        'Pemesanan tidak ditemukan, bukan milik Organizer ini, '
        'atau statusnya sudah berubah.',
      );
    }
  }

  /// Menolak pemesanan milik Organizer yang sedang login.
  Future<void> rejectBooking(
    String bookingId, {
    String? reason,
  }) async {
    final id = bookingId.trim();
    final normalizedReason =
        (reason ?? 'Pembayaran/posisi tidak disetujui').trim();

    if (id.isEmpty) throw Exception('ID pemesanan tidak valid.');
    if (normalizedReason.isEmpty) {
      throw Exception('Alasan penolakan harus diisi.');
    }

    final updated = await _client
        .from(table)
        .update({
          // Penolakan booking tidak membatalkan transaksi DANA secara otomatis.
          // Refund/cancel harus dijalankan lewat API DANA yang terpisah.
          'booking_status': 'rejected',
          'rejection_reason': normalizedReason,
          'approved_at': null,
          'approved_by': null,
        })
        .eq('id', id)
        .eq('organizer_id', _userId)
        .eq('booking_status', 'pending')
        .select('id');

    if ((updated as List).isEmpty) {
      throw Exception(
        'Pemesanan tidak ditemukan, bukan milik Organizer ini, '
        'atau statusnya sudah berubah.',
      );
    }
  }

  /// Membatalkan pesanan milik client yang sedang login.
  ///
  /// Hanya pesanan berstatus pending dan pembayaran pending yang dapat
  /// dibatalkan. Update dibatasi dengan client_id agar client tidak dapat
  /// membatalkan pesanan milik pengguna lain.
  Future<void> cancelMyBooking(String bookingId) async {
    final id = bookingId.trim();
    if (id.isEmpty) throw Exception('ID pemesanan tidak valid.');

    final updated = await _client
        .from(table)
        .update({'booking_status': 'cancelled'})
        .eq('id', id)
        .eq('client_id', _userId)
        .eq('booking_status', 'pending')
        .eq('payment_status', 'pending')
        .select('id');

    if ((updated as List).isEmpty) {
      throw Exception(
        'Pesanan tidak dapat dibatalkan. Pastikan pesanan masih menunggu '
        'dan pembayaran belum terverifikasi.',
      );
    }
  }

  /// Mengambil posisi yang sudah dipesan melalui RPC Supabase.
  Future<List<Map<String, dynamic>>> fetchEventBookingPositions(
    String eventId,
  ) async {
    final normalizedEventId = eventId.trim();
    if (normalizedEventId.isEmpty) {
      throw Exception('ID event tidak boleh kosong.');
    }

    final rows = await _client.rpc(
      'get_event_booking_positions',
      params: {'p_event_id': normalizedEventId},
    );

    return _toMapList(rows);
  }

  /// Posisi pending dan approved tidak dapat dipilih client lain.
  Future<Set<String>> fetchUnavailableItemCodes(String eventId) async {
    final rows = await _client
        .from(table)
        .select('item_code')
        .eq('event_id', eventId.trim())
        .inFilter('booking_status', ['pending', 'approved']);

    return (rows as List)
        .map((row) => (row['item_code'] ?? '').toString())
        .where((code) => code.isNotEmpty)
        .toSet();
  }

  /// Posisi yang sudah disetujui Organizer.
  Future<Set<String>> fetchApprovedItemCodes(String eventId) async {
    final rows = await _client
        .from(table)
        .select('item_code')
        .eq('event_id', eventId.trim())
        .eq('booking_status', 'approved');

    return (rows as List)
        .map((row) => (row['item_code'] ?? '').toString())
        .where((code) => code.isNotEmpty)
        .toSet();
  }
}
