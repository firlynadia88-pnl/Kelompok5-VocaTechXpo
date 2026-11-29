import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class DanaCheckoutResult {
  const DanaCheckoutResult({
    required this.webRedirectUrl,
    required this.partnerReferenceNo,
    required this.mode,
    required this.simulated,
    this.amount,
  });

  final Uri webRedirectUrl;
  final String partnerReferenceNo;
  final String mode;
  final bool simulated;
  final num? amount;

  bool get isMock => mode == 'mock';
}

class DanaPaymentService {
  DanaPaymentService({SupabaseClient? client, http.Client? httpClient})
      : _client = client ?? Supabase.instance.client,
        _http = httpClient ?? http.Client();

  final SupabaseClient _client;
  final http.Client _http;

  // Jalankan Flutter dengan:
  // --dart-define=DANA_API_BASE_URL=http://127.0.0.1:8080
  static const String _baseUrl = String.fromEnvironment('DANA_API_BASE_URL');
  static const Duration _timeout = Duration(seconds: 30);

  Uri get _apiBaseUri {
    final value = _baseUrl.trim();
    if (value.isEmpty) {
      throw StateError('DANA_API_BASE_URL belum diatur saat build aplikasi.');
    }
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty || !['http', 'https'].contains(uri.scheme)) {
      throw StateError('DANA_API_BASE_URL harus berupa alamat HTTP/HTTPS yang valid.');
    }
    return uri.replace(path: uri.path.replaceFirst(RegExp(r'/$'), ''), query: null, fragment: null);
  }

  Uri _endpoint(String path) {
    final base = _apiBaseUri;
    final prefix = base.path;
    return base.replace(path: '$prefix$path');
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw FormatException('Respons server bukan JSON (HTTP ${response.statusCode}).');
    }
    if (decoded is! Map) {
      throw const FormatException('Format respons server pembayaran tidak valid.');
    }
    final data = Map<String, dynamic>.from(decoded);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = data['error'] ?? data['message'] ?? 'HTTP ${response.statusCode}';
      throw Exception(message.toString());
    }
    return data;
  }

  /// Membaca mode backend agar label pembayaran di layar mengikuti .env server.
  Future<String> getPaymentMode() async {
    final response = await _http.get(_endpoint('/api/payments/mode')).timeout(_timeout);
    final data = _decodeObject(response);
    final mode = (data['mode'] ?? '').toString().trim().toLowerCase();
    if (mode != 'mock' && mode != 'dana') {
      throw const FormatException('Backend mengembalikan mode pembayaran yang tidak dikenal.');
    }
    return mode;
  }

  /// Mengirim bookingId saja. Nominal dihitung ulang di backend dari database.
  Future<DanaCheckoutResult> createCheckout({
    required String bookingId,
    required String platform,
  }) async {
    final normalizedId = bookingId.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError('ID pesanan tidak boleh kosong.');
    }

    final session = _client.auth.currentSession;
    if (session == null || session.accessToken.isEmpty) {
      throw StateError('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    final response = await _http
        .post(
          _endpoint('/api/payments/dana/create'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: jsonEncode({
            'bookingId': normalizedId,
            'platform': platform.toUpperCase() == 'WEB' ? 'WEB' : 'APP',
          }),
        )
        .timeout(_timeout);

    final data = _decodeObject(response);
    final rawMode = (data['mode'] ?? '').toString().trim().toLowerCase();
    final rawProvider = (data['provider'] ?? '').toString().trim().toUpperCase();
    final mode = rawMode.isNotEmpty
        ? rawMode
        : (data['simulated'] == true || rawProvider == 'MOCK' ? 'mock' : 'dana');
    if (mode != 'mock' && mode != 'dana') {
      throw const FormatException('Mode pembayaran dari backend tidak valid.');
    }

    final redirect = (data['webRedirectUrl'] ?? data['redirectUrl'] ?? '').toString().trim();
    final partnerRef = (data['partnerReferenceNo'] ?? '').toString().trim();
    final checkoutUri = Uri.tryParse(redirect);
    if (checkoutUri == null || !checkoutUri.hasAuthority || checkoutUri.host.isEmpty) {
      throw const FormatException('Backend tidak mengirim URL checkout yang valid.');
    }

    if (mode == 'dana' && checkoutUri.scheme != 'https') {
      throw const FormatException('Checkout DANA harus menggunakan URL HTTPS yang valid.');
    }
    if (mode == 'mock') {
      if (!['http', 'https'].contains(checkoutUri.scheme)) {
        throw const FormatException('URL checkout Mock harus menggunakan HTTP atau HTTPS.');
      }
      final isLocalHttp = checkoutUri.scheme == 'http' &&
          ['localhost', '127.0.0.1', '::1'].contains(checkoutUri.host);
      if (checkoutUri.scheme == 'http' && !isLocalHttp) {
        throw const FormatException('Checkout Mock melalui HTTP hanya diizinkan untuk localhost. Gunakan HTTPS untuk server publik.');
      }
    }
    if (partnerRef.isEmpty) {
      throw const FormatException('Referensi pembayaran tidak ditemukan dari server.');
    }

    final amountValue = data['amount'];
    final amount = amountValue is num ? amountValue : num.tryParse('$amountValue');
    return DanaCheckoutResult(
      webRedirectUrl: checkoutUri,
      partnerReferenceNo: partnerRef,
      mode: mode,
      simulated: data['simulated'] == true || mode == 'mock',
      amount: amount,
    );
  }

  void dispose() => _http.close();
}
