import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class ReviewService {
  ReviewService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String tableName = 'event_reviews';
  static const String _storageBucket = 'voca-media';

  Future<List<Map<String, dynamic>>> fetchReviewTargets() async {
    final response = await _client.rpc('get_review_targets');

    return (response as List).map((item) {
      final row = Map<String, dynamic>.from(item as Map);
      return {
        'id': row['target_id'].toString(),
        'name': (row['target_name'] ?? 'Tanpa nama').toString(),
        'subtitle': (row['target_subtitle'] ?? '').toString(),
        'kind': (row['target_kind'] ?? 'event').toString(),
      };
    }).toList();
  }

  Future<Map<String, dynamic>> fetchCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    final row = await _client
        .from('profiles')
        .select('username, avatar_emoji, avatar_url')
        .eq('id', user.id)
        .maybeSingle();

    final metadata = user.userMetadata ?? <String, dynamic>{};
    final metadataName =
        metadata['username'] ?? metadata['full_name'] ?? metadata['name'];

    return {
      'username': (row?['username'] ??
              metadataName ??
              user.email?.split('@').first ??
              'Pengunjung')
          .toString(),
      'avatar_emoji': (row?['avatar_emoji'] ?? 'bunny').toString(),
      'avatar_url': row?['avatar_url']?.toString(),
    };
  }

  Future<void> saveProfileAvatar(String avatarEmoji) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    await _client
        .from('profiles')
        .update({'avatar_emoji': avatarEmoji, 'avatar_url': null}).eq('id', user.id);
  }


  Future<String> uploadProfileAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Silakan login terlebih dahulu.');
    if (bytes.isEmpty) throw Exception('File foto profil kosong.');
    final rawExtension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    final extension = const ['png', 'jpg', 'jpeg', 'webp'].contains(rawExtension)
        ? rawExtension
        : 'jpg';
    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final path = '${user.id}/profile/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await _client.storage.from(_storageBucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return _client.storage.from(_storageBucket).getPublicUrl(path);
  }

  Future<void> saveProfileAvatarImage(String imageUrl) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Silakan login terlebih dahulu.');
    await _client.from('profiles').update({'avatar_url': imageUrl}).eq('id', user.id);
  }

  /// Upload foto avatar ulasan ke Supabase Storage dan mengembalikan URL publik.
  ///
  /// Bucket yang digunakan: [voca-media].
  Future<String> uploadReviewImage({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }
    if (bytes.isEmpty) {
      throw Exception('File gambar kosong atau tidak dapat dibaca.');
    }

    final rawExtension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    final extension = const ['png', 'jpg', 'jpeg', 'webp']
            .contains(rawExtension)
        ? rawExtension
        : 'jpg';

    final contentType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };

    final path =
        '${user.id}/reviews/${DateTime.now().microsecondsSinceEpoch}.$extension';

    await _client.storage.from(_storageBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            upsert: false,
          ),
        );

    return _client.storage.from(_storageBucket).getPublicUrl(path);
  }

  Future<void> submitReview({
    required String userName,
    required String eventName,
    required String eventId,
    required String targetType,
    required int rating,
    required String review,
    required String avatarEmoji,
    String? avatarImageUrl,
    String? reviewImageUrl,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    final isEvent = targetType == 'event';

    await _client.from(tableName).insert({
      'user_id': user.id,
      'event_id': isEvent ? eventId : null,
      'target_id': eventId,
      'target_type': targetType,
      'event_name': eventName,
      'user_name': userName.trim(),
      'avatar_emoji': avatarEmoji,
      'avatar_image_url': avatarImageUrl,
      'review_image_url': reviewImageUrl,
      'rating': rating,
      'review': review.trim(),
    });
  }

  Stream<List<Map<String, dynamic>>> watchReviews({
    String? eventId,
    List<String>? eventIds,
  }) {
    return _client
        .from(tableName)
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((rows) {
      var result =
          rows.map((row) => Map<String, dynamic>.from(row)).toList();

      if (eventId != null && eventId.isNotEmpty) {
        result = result.where((row) {
          final id = row['target_id'] ?? row['event_id'];
          return id?.toString() == eventId;
        }).toList();
      }

      if (eventIds != null) {
        final allowed = eventIds.toSet();
        result = result.where((row) {
          final id = row['target_id'] ?? row['event_id'];
          return allowed.contains(id?.toString());
        }).toList();
      }

      return result;
    });
  }

  Future<void> updateReview({
    required String reviewId,
    required int rating,
    required String review,
    String? avatarImageUrl,
    String? reviewImageUrl,
  }) async {
    await _client.from(tableName).update({
      'rating': rating,
      'review': review.trim(),
      'avatar_image_url': avatarImageUrl,
      'review_image_url': reviewImageUrl,
    }).eq('id', reviewId);
  }

  Future<void> deleteReview(String reviewId) async {
    await _client.from(tableName).delete().eq('id', reviewId);
  }

  Future<void> replyToReview({
    required String reviewId,
    required String reply,
  }) async {
    await _client.from(tableName).update({
      'organizer_reply': reply.trim(),
      'replied_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', reviewId);
  }

  Future<void> deleteReply(String reviewId) async {
    await _client.from(tableName).update({
      'organizer_reply': null,
      'replied_at': null,
    }).eq('id', reviewId);
  }

  Future<List<String>> fetchMyEventIds() async {
    final response = await _client.rpc('get_my_review_target_ids');

    return (response as List)
        .map((row) => row['target_id'].toString())
        .toList();
  }
}
