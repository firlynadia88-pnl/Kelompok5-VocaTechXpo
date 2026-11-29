
import 'package:flutter/material.dart';
import 'rating_stars.dart';

class ReviewCard extends StatelessWidget {
  final String userName;
  final String eventName;
  final String review;
  final int rating;
  final String date;
  final String? avatarUrl;
  final String? organizerReply;
  final VoidCallback? onReply;

  const ReviewCard({
    super.key,
    required this.userName,
    required this.eventName,
    required this.review,
    required this.rating,
    required this.date,
    this.avatarUrl,
    this.organizerReply,
    this.onReply,
  });

  static const Color primaryPurple = Color(0xFF581C87);
  static const Color darkPurple = Color(0xFF2E1065);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 18,
        horizontal: 16,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white12
                : Colors.grey.shade200,
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rating dan tanggal
          Row(
            children: [
              RatingStars(
                rating: rating,
                size: 21,
              ),
              const SizedBox(width: 8),
              Text(
                date,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white54 : Colors.grey,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Foto profil dan nama pengguna
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFFEDE9FE),
                backgroundImage:
                    avatarUrl != null && avatarUrl!.isNotEmpty
                        ? NetworkImage(avatarUrl!)
                        : null,
                child: avatarUrl == null || avatarUrl!.isEmpty
                    ? const Icon(
                        Icons.person,
                        color: primaryPurple,
                        size: 19,
                      )
                    : null,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isDark ? Colors.white : darkPurple,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      eventName,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Isi ulasan
          Text(
            review,
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: isDark
                  ? Colors.white70
                  : const Color(0xFF475569),
            ),
          ),

          // Balasan Organizer
          if (organizerReply != null &&
              organizerReply!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: isDark
                    ? primaryPurple.withOpacity(0.2)
                    : const Color(0xFFF5F0FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: primaryPurple.withOpacity(0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.storefront_rounded,
                        size: 16,
                        color: primaryPurple,
                      ),
                      SizedBox(width: 7),
                      Text(
                        'Balasan Organizer',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: primaryPurple,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Text(
                    organizerReply!,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: isDark
                          ? Colors.white70
                          : const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Tombol balas untuk Organizer
          if (onReply != null) ...[
            const SizedBox(height: 12),

            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onReply,
                icon: const Icon(
                  Icons.reply_rounded,
                  size: 17,
                ),
                label: const Text(
                  'Balas Ulasan',
                  style: TextStyle(fontSize: 12),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: primaryPurple,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
