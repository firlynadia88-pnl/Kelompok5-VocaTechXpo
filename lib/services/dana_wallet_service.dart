import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class DanaWalletStatus {
  const DanaWalletStatus({
    required this.connected,
    this.balance,
    this.checkedAt,
    this.message,
  });

  final bool connected;
  final num? balance;
  final DateTime? checkedAt;
  final String? message;

  factory DanaWalletStatus.fromJson(Map<String, dynamic> json) {
    return DanaWalletStatus(
      connected: json['connected'] == true,
      balance: json['balance'] is num ? json['balance'] as num : null,
      checkedAt: DateTime.tryParse((json['checkedAt'] ?? '').toString()),
    );
  }
}

class DanaWalletService {
  DanaWalletService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  // Jalankan Flutter Web/desktop dengan --dart-define=DANA_API_BASE_URL=https://domain-backend
  // Android Emulator gunakan http://10.0.2.2:8080, bukan localhost.
  static const String _baseUrl = String.fromEnvironment(
    'DANA_API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<Map<String, String>> _headers() async {
    final session = Supabase.instance.client.auth.currentSession;
    final token = session?.accessToken;
    if (token == null || token.isEmpty) {
      throw Exception('Sesi login berakhir. Silakan login kembali.');
    }
    return {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
  }

  Map<String, dynamic> _decode(http.Response response) {
    final body = jsonDecode(response.body);
    final json = body is Map<String, dynamic>
        ? body
        : <String, dynamic>{};
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception((json['error'] ?? 'Permintaan DANA gagal.').toString());
    }
    return json;
  }

  Future<bool> checkConnection() async {
    final response = await _client.get(
      _uri('/api/dana/binding/status'),
      headers: await _headers(),
    );
    return _decode(response)['connected'] == true;
  }

  Future<Uri> startBinding() async {
    final response = await _client.post(
      _uri('/api/dana/binding/start'),
      headers: await _headers(),
      body: jsonEncode(<String, dynamic>{}),
    );
    final json = _decode(response);
    final url = Uri.tryParse((json['authorizationUrl'] ?? '').toString());
    if (url == null || url.scheme != 'https') {
      throw Exception('URL penautan DANA tidak valid.');
    }
    return url;
  }

  Future<DanaWalletStatus> fetchBalance() async {
    final response = await _client.get(
      _uri('/api/dana/balance'),
      headers: await _headers(),
    );
    return DanaWalletStatus.fromJson(_decode(response));
  }

  void dispose() => _client.close();
}
