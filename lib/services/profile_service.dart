import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/profile_model.dart';

class ProfileService {
  ProfileService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  static const String profileTable = 'profiles';
  static const String avatarBucket = 'profile-avatars';

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Pengguna belum login.');
    return id;
  }

  Future<ProfileModel?> fetchMyProfile() async {
    final row = await _client
        .from(profileTable)
        .select()
        .eq('id', _userId)
        .maybeSingle();
    return row == null ? null : ProfileModel.fromMap(row);
  }

  Future<void> updateMyProfile(Map<String, dynamic> values) async {
    const allowed = {
      'username', 'nim', 'email', 'phone', 'jurusan', 'prodi',
      'angkatan', 'ukm', 'bio', 'avatar_url',
    };
    final safeValues = <String, dynamic>{
      for (final entry in values.entries)
        if (allowed.contains(entry.key)) entry.key: entry.value,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (safeValues.length == 1) return;
    await _client.from(profileTable).update(safeValues).eq('id', _userId);
  }

  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileExtension,
  }) async {
    final ext = fileExtension.toLowerCase().replaceAll('.', '');
    const allowed = {'jpg', 'jpeg', 'png', 'webp'};
    if (!allowed.contains(ext)) {
      throw ArgumentError('Format foto harus JPG, PNG, atau WEBP.');
    }
    final path = '$_userId/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _client.storage.from(avatarBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: switch (ext) {
              'png' => 'image/png',
              'webp' => 'image/webp',
              _ => 'image/jpeg',
            },
          ),
        );
    final url = _client.storage.from(avatarBucket).getPublicUrl(path);
    await updateMyProfile({'avatar_url': url});
    return url;
  }
}
