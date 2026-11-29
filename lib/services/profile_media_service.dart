import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Upload foto profil ke Supabase Storage lalu simpan URL pada profiles.avatar_url.
/// Bucket yang digunakan: avatars (public).
class ProfileMediaService {
  ProfileMediaService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  static const String bucket = 'avatars';

  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (userId.trim().isEmpty) {
      throw Exception('Pengguna belum login.');
    }
    if (bytes.isEmpty) {
      throw Exception('File gambar kosong atau gagal dibaca.');
    }

    final extension = _extension(fileName);
    final path = '$userId/avatar_${DateTime.now().millisecondsSinceEpoch}.$extension';
    final contentType = extension == 'png'
        ? 'image/png'
        : extension == 'webp'
            ? 'image/webp'
            : 'image/jpeg';

    await _client.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            upsert: true,
          ),
        );

    final url = _client.storage.from(bucket).getPublicUrl(path);
    await _client.from('profiles').update({
      'avatar_url': url,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', userId);

    return url;
  }

  String _extension(String name) {
    final ext = name.split('.').last.toLowerCase();
    if (ext == 'png' || ext == 'webp') return ext;
    return 'jpg';
  }
}
