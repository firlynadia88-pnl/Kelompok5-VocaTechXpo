import 'dart:ui';

import 'package:flutter/material.dart';
import '../../services/notification_service.dart';

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({
    super.key,
    required this.isOrganizer,
    this.isDarkMode = false,
    this.onNotificationSelected,
  });

  final bool isOrganizer;
  final bool isDarkMode;
  final ValueChanged<Map<String, dynamic>>? onNotificationSelected;

  @override
  State<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  static const Color _purple = Color(0xFF581C87);
  static const Color _accent = Color(0xFF8B5CF6);
  final NotificationService _service = NotificationService();
  late final Stream<List<Map<String, dynamic>>> _notifications = _service.watchNotifications();
  bool _markingAll = false;

  bool get _dark => widget.isDarkMode;
  Color get _ink => _dark ? const Color(0xFFF5ECFF) : const Color(0xFF24183F);
  Color get _muted => _dark ? const Color(0xFFB8AFCB) : const Color(0xFF817895);

  Future<void> _markAll() async {
    if (_markingAll) return;
    setState(() => _markingAll = true);
    try {
      await _service.markAllAsRead();
      if (mounted) _showMessage('Semua notifikasi sudah dibaca.');
    } catch (error) {
      if (mounted) _showMessage('Gagal memperbarui notifikasi: $error');
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _openNotification(Map<String, dynamic> row) async {
    try {
      if (row['is_read'] != true) {
        await _service.markAsRead(row['id'].toString());
      }
    } catch (error) {
      if (mounted) _showMessage('Notifikasi tidak dapat diperbarui: $error');
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onNotificationSelected?.call(row);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'chat_handoff':
      case 'chat_message':
      case 'chat_reply':
        return Icons.chat_bubble_outline_rounded;
      case 'booking_created':
      case 'booking_status':
        return Icons.event_available_outlined;
      case 'payment_status':
        return Icons.account_balance_wallet_outlined;
      case 'review_new':
      case 'review_reply':
        return Icons.star_outline_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  Color _iconColor(String type) {
    switch (type) {
      case 'chat_handoff':
      case 'chat_message':
      case 'chat_reply':
        return const Color(0xFF5274D8);
      case 'booking_created':
      case 'booking_status':
        return const Color(0xFF15966B);
      case 'payment_status':
        return const Color(0xFFB7791F);
      case 'review_new':
      case 'review_reply':
        return const Color(0xFFD69E20);
      default:
        return _accent;
    }
  }

  String _timeLabel(dynamic raw) {
    final date = DateTime.tryParse((raw ?? '').toString())?.toLocal();
    if (date == null) return '';
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day) {
      return 'Kemarin';
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
  }

  Widget _glassCard({required Widget child, EdgeInsets padding = EdgeInsets.zero}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _dark
                  ? [const Color(0xDD241832), const Color(0xCC302044)]
                  : [Colors.white.withValues(alpha: .88), const Color(0xFFF0EAFF).withValues(alpha: .78)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _dark ? const Color(0xFF594477) : Colors.white.withValues(alpha: .95)),
            boxShadow: [BoxShadow(color: _purple.withValues(alpha: .07), blurRadius: 20, offset: const Offset(0, 7))],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _notificationTile(Map<String, dynamic> row) {
    final type = (row['notification_type'] ?? 'general').toString();
    final unread = row['is_read'] != true;
    final color = _iconColor(type);
    return _glassCard(
      padding: const EdgeInsets.all(14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => _openNotification(row),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: _dark ? .22 : .12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_iconFor(type), color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            (row['title'] ?? 'Notifikasi').toString(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: _ink, fontWeight: unread ? FontWeight.w900 : FontWeight.w700, fontSize: 13),
                          ),
                        ),
                        if (unread)
                          Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      (row['body'] ?? '').toString(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
                    ),
                    const SizedBox(height: 7),
                    Text(_timeLabel(row['created_at']), style: TextStyle(color: _muted.withValues(alpha: .85), fontSize: 9, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Icon(Icons.chevron_right_rounded, color: _muted, size: 19),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFE9DEFF), Color(0xFFDDE9FF)]),
                borderRadius: BorderRadius.circular(25),
              ),
              child: const Icon(Icons.notifications_off_outlined, color: _purple, size: 34),
            ),
            const SizedBox(height: 14),
            Text('Belum ada notifikasi', style: TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            Text('Pemberitahuan baru akan muncul di halaman ini.', textAlign: TextAlign.center, style: TextStyle(color: _muted, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _dark ? const Color(0xFF100B1D) : const Color(0xFFF7F4FF),
      appBar: AppBar(
        backgroundColor: _dark ? const Color(0xFF1B1528) : Colors.white.withValues(alpha: .9),
        foregroundColor: _ink,
        elevation: 0,
        title: Text(widget.isOrganizer ? 'Notifikasi Organizer' : 'Notifikasi', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        actions: [
          TextButton.icon(
            onPressed: _markingAll ? null : _markAll,
            icon: _markingAll ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.done_all_rounded, size: 17),
            label: const Text('Baca semua'),
          ),
          const SizedBox(width: 7),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _dark
                ? const [Color(0xFF100B1D), Color(0xFF20152F), Color(0xFF100B1D)]
                : const [Color(0xFFF8F5FF), Color(0xFFEEF3FF), Color(0xFFF9F7FF)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _notifications,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text('Gagal memuat notifikasi: ${snapshot.error}', style: TextStyle(color: _muted)));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator(color: _accent));
                  }
                  final rows = snapshot.data!;
                  final unread = rows.where((row) => row['is_read'] != true).length;
                  if (rows.isEmpty) return _emptyState();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    children: [
                      _glassCard(
                        padding: const EdgeInsets.all(17),
                        child: Row(
                          children: [
                            Container(width: 44, height: 44, decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF9B78FF), Color(0xFF5578DE)]), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.notifications_active_outlined, color: Colors.white)),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${rows.length} notifikasi', style: TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w900)), const SizedBox(height: 3), Text('$unread belum dibaca', style: TextStyle(color: _muted, fontSize: 10))])),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (int i = 0; i < rows.length; i++) ...[
                        _notificationTile(rows[i]),
                        if (i != rows.length - 1) const SizedBox(height: 9),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
