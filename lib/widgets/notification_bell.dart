import 'dart:async';

import 'package:flutter/material.dart';

import '../services/notification_service.dart';

/// Lonceng notifikasi dengan badge realtime dan popup ketika notifikasi baru masuk.
class NotificationBell extends StatefulWidget {
  const NotificationBell({
    super.key,
    required this.onPressed,
    this.isDarkMode = false,
    this.size = 40,
    this.showPopup = true,
  });

  final VoidCallback onPressed;
  final bool isDarkMode;
  final double size;
  final bool showPopup;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  final NotificationService _service = NotificationService();
  StreamSubscription<int>? _unreadSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _notificationSubscription;

  int _unreadCount = 0;
  bool _receivedInitialSnapshot = false;
  final Set<String> _knownNotificationIds = <String>{};

  @override
  void initState() {
    super.initState();
    _listenUnreadCount();
    _listenForNewNotifications();
  }

  void _listenUnreadCount() {
    _unreadSubscription = _service.watchUnreadCount().listen(
      (count) {
        if (!mounted) return;
        setState(() => _unreadCount = count);
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Gagal memantau jumlah notifikasi: $error');
      },
    );
  }

  void _listenForNewNotifications() {
    _notificationSubscription = _service.watchNotifications(limit: 30).listen(
      _handleNotificationSnapshot,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Gagal memantau notifikasi baru: $error');
      },
    );
  }

  void _handleNotificationSnapshot(List<Map<String, dynamic>> rows) {
    final currentIds = rows
        .map((row) => (row['id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet();

    // Snapshot pertama menjadi baseline; notifikasi lama tidak memunculkan popup.
    if (!_receivedInitialSnapshot) {
      _knownNotificationIds.addAll(currentIds);
      _receivedInitialSnapshot = true;
      return;
    }

    final newRows = rows.where((row) {
      final id = (row['id'] ?? '').toString();
      return id.isNotEmpty && !_knownNotificationIds.contains(id);
    }).toList(growable: false);

    _knownNotificationIds.addAll(currentIds);
    if (newRows.isNotEmpty && widget.showPopup) {
      _showNotificationPopup(newRows.first);
    }
  }

  void _showNotificationPopup(Map<String, dynamic> notification) {
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final title = (notification['title'] ?? 'Notifikasi baru').toString();
    final body = (notification['body'] ?? '').toString();

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          backgroundColor: widget.isDarkMode
              ? const Color(0xFF30213F)
              : const Color(0xFF3D2463),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: const Color(0xFFB99AFB).withValues(alpha: .55),
            ),
          ),
          content: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'LIHAT',
            textColor: const Color(0xFFD8C8FF),
            onPressed: widget.onPressed,
          ),
        ),
      );
  }

  @override
  void dispose() {
    _unreadSubscription?.cancel();
    _notificationSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final background = widget.isDarkMode
        ? const Color(0xFF263449)
        : const Color(0xFFF1F5F9);
    final foreground = widget.isDarkMode
        ? Colors.white
        : const Color(0xFF21163F);

    return Semantics(
      button: true,
      label: _unreadCount == 0
          ? 'Buka notifikasi'
          : 'Buka notifikasi, $_unreadCount belum dibaca',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Material(
          color: background,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onPressed,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  color: foreground,
                  size: 21,
                ),
                if (_unreadCount > 0)
                  Positioned(
                    right: 3,
                    top: 2,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: child,
                      ),
                      child: Container(
                        key: ValueKey<int>(_unreadCount),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          shape: BoxShape.circle,
                          border: Border.all(color: background, width: 1.2),
                        ),
                        child: Text(
                          _unreadCount > 99 ? '99+' : '$_unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
