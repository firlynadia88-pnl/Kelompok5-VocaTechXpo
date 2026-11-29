
import 'package:flutter/material.dart';

class EventRecapData {
  final String id;
  final String eventName;
  final String category;
  final String date;
  final int visitors;
  final int totalBooths;
  final int occupiedBooths;
  final String status;
  final String? imageUrl;

  const EventRecapData({
    required this.id,
    required this.eventName,
    required this.category,
    required this.date,
    required this.visitors,
    required this.totalBooths,
    required this.occupiedBooths,
    required this.status,
    this.imageUrl,
  });
}

class EventRecap extends StatelessWidget {
  final List<EventRecapData> events;
  final bool isLoading;
  final VoidCallback? onSeeAll;
  final Function(EventRecapData event)? onEventTap;

  const EventRecap({
    super.key,
    this.events = const [],
    this.isLoading = false,
    this.onSeeAll,
    this.onEventTap,
  });

  static const Color primaryPurple = Color(0xFF581C87);
  static const Color darkPurple = Color(0xFF2E1065);

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // HEADER
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primaryPurple.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.event_note_rounded,
                color: primaryPurple,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rekap Event',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : darkPurple,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Ringkasan kegiatan event Anda',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? Colors.white54
                          : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),

            TextButton(
              onPressed: onSeeAll,
              child: const Text(
                'Lihat Selengkapnya',
                style: TextStyle(
                  fontSize: 10,
                  color: primaryPurple,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // CONTENT
        if (isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(30),
              child: CircularProgressIndicator(
                color: primaryPurple,
              ),
            ),
          )
        else if (events.isEmpty)
          _buildEmptyState(isDark)
        else
          ...events.take(4).map(
                (event) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildEventCard(
                    event,
                    isDark,
                  ),
                ),
              ),
      ],
    );
  }

  Widget _buildEventCard(
    EventRecapData event,
    bool isDark,
  ) {
    final statusColor = _getStatusColor(event.status);

    final occupancy = event.totalBooths > 0
        ? (event.occupiedBooths / event.totalBooths)
            .clamp(0.0, 1.0)
        : 0.0;

    return Material(
      color: isDark
          ? const Color(0xFF1E293B)
          : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onEventTap == null
            ? null
            : () => onEventTap!(event),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark
                  ? Colors.white12
                  : const Color(0xFFEDE7F6),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // EVENT ICON
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: primaryPurple.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: event.imageUrl != null &&
                            event.imageUrl!.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              event.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(
                                Icons.event_rounded,
                                color: primaryPurple,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.event_rounded,
                            color: primaryPurple,
                            size: 25,
                          ),
                  ),

                  const SizedBox(width: 12),

                  // EVENT INFORMATION
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.eventName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : darkPurple,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Text(
                          event.category,
                          style: TextStyle(
                            fontSize: 10,
                            color: isDark
                                ? Colors.white60
                                : Colors.grey.shade600,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Row(
                          children: [
                            Icon(
                              Icons.calendar_month_rounded,
                              size: 12,
                              color: Colors.grey.shade500,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              event.date,
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark
                                    ? Colors.white60
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // STATUS
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      event.status,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              Divider(
                color: isDark
                    ? Colors.white12
                    : Colors.grey.shade200,
                height: 1,
              ),

              const SizedBox(height: 14),

              // EVENT STATISTICS
              Row(
                children: [
                  Expanded(
                    child: _buildInfo(
                      Icons.people_alt_rounded,
                      'Pengunjung',
                      event.visitors.toString(),
                      isDark,
                    ),
                  ),

                  Expanded(
                    child: _buildInfo(
                      Icons.storefront_rounded,
                      'Booth Terisi',
                      '${event.occupiedBooths}/${event.totalBooths}',
                      isDark,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // OCCUPANCY PROGRESS
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Kapasitas Booth',
                      style: TextStyle(
                        fontSize: 10,
                        color: isDark
                            ? Colors.white60
                            : Colors.grey.shade600,
                      ),
                    ),
                  ),
                  Text(
                    '${(occupancy * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: primaryPurple,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 7),

              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: occupancy,
                  minHeight: 7,
                  backgroundColor: isDark
                      ? Colors.white12
                      : const Color(0xFFEDE7F6),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(
                    primaryPurple,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfo(
    IconData icon,
    String label,
    String value,
    bool isDark,
  ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 17,
          color: primaryPurple,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  color: isDark
                      ? Colors.white54
                      : Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? Colors.white
                      : darkPurple,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 35,
        horizontal: 20,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white12
              : const Color(0xFFEDE7F6),
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_busy_rounded,
            size: 42,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 10),
          Text(
            'Belum Ada Rekap Event',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : darkPurple,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Event yang Anda buat akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: isDark
                  ? Colors.white54
                  : Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'berlangsung':
        return Colors.green;
      case 'selesai':
        return Colors.blue;
      case 'akan datang':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }
}
