import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'shared_messages_screen.dart';

class ChatRoomsScreen extends StatefulWidget {
  final bool isOrganizer;
  final VoidCallback? onBack;

  const ChatRoomsScreen({
    super.key,
    required this.isOrganizer,
    this.onBack,
  });

  @override
  State<ChatRoomsScreen> createState() => _ChatRoomsScreenState();
}

class _ChatRoomsScreenState extends State<ChatRoomsScreen> {
  static const Color _purple = Color(0xFF581C87);
  static const Color _accent = Color(0xFF8B5CF6);

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static const List<String> _ukmList = [
    'UKM Edelweis',
    'UKM Taekwondo',
    'UKM Polyrobocom',
    'UKM Merpati Putih',
    'BEM',
    'HIMATIK',
    'HIMABIS',
    'HIMA ELEKTRO',
    'HIMA MESIN',
    'HIMA SIPIL',
    'Wirausaha Mahasiswa Mandiri (UMKM)',
    'UKM IECLOP (Improving English Club of Polytechnic)',
    'UKM LDK-FORDIMA',
    'UKM POLICY (Polytechnic Linux Community)',
    'UKM Sanggar Seni',
  ];

  final TextEditingController _searchController = TextEditingController();
  late final Stream<List<Map<String, dynamic>>> _roomsStream;

  String _searchQuery = '';
  String _selectedFilter = 'Semua';
  String _organizerUkm = '';
  String? _organizerProfileError;
  bool _organizerProfileLoading = false;

  @override
  void initState() {
    super.initState();
    _roomsStream = Supabase.instance.client
        .from('conversations')
        .stream(primaryKey: ['id'])
        .order('last_message_at', ascending: false);

    _selectedFilter = widget.isOrganizer ? 'Organizer' : 'Semua';
    if (widget.isOrganizer) {
      _organizerProfileLoading = true;
      _loadOrganizerUkm();
    }
  }

  String _normalizeUkm(dynamic value) {
    return (value ?? '')
        .toString()
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  List<Map<String, dynamic>> _deduplicateRooms(
    List<Map<String, dynamic>> source,
  ) {
    final unique = <String, Map<String, dynamic>>{};

    DateTime roomDate(Map<String, dynamic> room) {
      return DateTime.tryParse(
            (room['last_message_at'] ?? room['created_at'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0);
    }

    for (final room in source) {
      final ownerId = (room['client_id'] ?? room['user_id'] ?? '').toString();
      final topic = _normalizeUkm(room['topic']);
      final roomId = (room['id'] ?? '').toString();
      final key = ownerId.isEmpty || topic.isEmpty
          ? roomId
          : '$ownerId|$topic';
      final previous = unique[key];

      if (previous == null || roomDate(room).isAfter(roomDate(previous))) {
        unique[key] = room;
      }
    }

    final result = unique.values.toList();
    result.sort((a, b) => roomDate(b).compareTo(roomDate(a)));
    return result;
  }

  Future<void> _loadOrganizerUkm() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      if (!mounted) return;
      setState(() {
        _organizerUkm = '';
        _organizerProfileError = 'Sesi Organizer tidak ditemukan. Silakan login kembali.';
        _organizerProfileLoading = false;
      });
      return;
    }

    try {
      final profile = await client
          .from('profiles')
          .select('ukm')
          .eq('id', user.id)
          .maybeSingle();

      final ukm = (profile?['ukm'] ?? user.userMetadata?['ukm'] ?? '')
          .toString()
          .trim();

      if (!mounted) return;
      setState(() {
        _organizerUkm = ukm;
        _organizerProfileError = ukm.isEmpty
            ? 'UKM belum tercatat pada profil Organizer. Lengkapi pilihan UKM pada profil akun Organizer.'
            : null;
        _organizerProfileLoading = false;
      });
    } catch (error) {
      final fallbackUkm = (user.userMetadata?['ukm'] ?? '').toString().trim();
      if (!mounted) return;
      setState(() {
        _organizerUkm = fallbackUkm;
        _organizerProfileError = fallbackUkm.isEmpty
            ? 'Profil UKM Organizer tidak dapat dibaca: $error'
            : null;
        _organizerProfileLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showSelectUkmDialog() async {
    if (widget.isOrganizer) return;
    String? selectedUkm;
    bool isOpening = false;
    String? errorMessage;

    final roomResult = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: .68),
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 18,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 650,
                  maxHeight: MediaQuery.sizeOf(dialogContext).height * .88,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(25),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xD9160F25),
                            Color(0xDA221735),
                            Color(0xD8171024),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(
                          color: const Color(0xAA9B72CF),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .42),
                            blurRadius: 34,
                            spreadRadius: 2,
                            offset: const Offset(0, 16),
                          ),
                          BoxShadow(
                            color: _accent.withValues(alpha: .10),
                            blurRadius: 28,
                            spreadRadius: -4,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(22, 17, 13, 15),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.tune_rounded,
                                  color: Color(0xFFB88BFF),
                                  size: 21,
                                ),
                                const SizedBox(width: 13),
                                const Expanded(
                                  child: Text(
                                    'Pilih UKM...',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                      fontSize: 17,
                                      letterSpacing: .1,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Tutup',
                                  onPressed: isOpening
                                      ? null
                                      : () => Navigator.pop(dialogContext),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: Colors.white.withValues(alpha: .72),
                                    size: 23,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(22, 0, 22, 15),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Pilih UKM yang ingin kamu hubungi. Room akan masuk ke Organizer yang terdaftar pada UKM tersebut.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .66),
                                  fontSize: 11.5,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: Colors.white.withValues(alpha: .11),
                          ),
                          if (errorMessage != null)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.fromLTRB(17, 13, 17, 0),
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: const Color(0x44EF4444),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0x88FCA5A5),
                                ),
                              ),
                              child: Text(
                                errorMessage!,
                                style: const TextStyle(
                                  color: Color(0xFFFFB4B4),
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          Flexible(
                            child: isOpening
                                ? Padding(
                                    padding: const EdgeInsets.all(42),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(
                                          width: 25,
                                          height: 25,
                                          child: CircularProgressIndicator(
                                            color: Color(0xFFB88BFF),
                                            strokeWidth: 2.5,
                                          ),
                                        ),
                                        const SizedBox(height: 15),
                                        Text(
                                          'Membuka ruang obrolan UKM...',
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: .78),
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView.separated(
                                    shrinkWrap: true,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 17,
                                      vertical: 9,
                                    ),
                                    itemCount: _ukmList.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      indent: 22,
                                      endIndent: 10,
                                      color: Colors.white.withValues(alpha: .075),
                                    ),
                                    itemBuilder: (context, index) {
                                      final ukmName = _ukmList[index];
                                      final isSelected = selectedUkm == ukmName;

                                      return Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(13),
                                          onTap: isOpening
                                              ? null
                                              : () async {
                                                  setModalState(() {
                                                    selectedUkm = ukmName;
                                                    isOpening = true;
                                                    errorMessage = null;
                                                  });

                                                  try {
                                                    final user = Supabase.instance.client.auth.currentUser;
                                                    if (user == null) {
                                                      throw StateError(
                                                        'Silakan login terlebih dahulu untuk memulai percakapan.',
                                                      );
                                                    }
                                                    final meta = user.userMetadata ?? <String, dynamic>{};
                                                    final clientName = (meta['username'] ??
                                                            meta['full_name'] ??
                                                            user.email?.split('@').first ??
                                                            'Mahasiswa')
                                                        .toString();

                                                    final existingRooms = await Supabase.instance.client
                                                        .from('conversations')
                                                        .select()
                                                        .or('client_id.eq.${user.id},user_id.eq.${user.id}')
                                                        .eq('topic', ukmName)
                                                        .order('last_message_at', ascending: false)
                                                        .limit(1);

                                                    if (existingRooms.isNotEmpty) {
                                                      if (dialogContext.mounted) {
                                                        Navigator.pop(
                                                          dialogContext,
                                                          Map<String, dynamic>.from(existingRooms.first),
                                                        );
                                                      }
                                                      return;
                                                    }

                                                    final inserted = await Supabase.instance.client
                                                        .from('conversations')
                                                        .insert({
                                                          'user_id': user.id,
                                                          'client_id': user.id,
                                                          'client_name': clientName,
                                                          'topic': ukmName,
                                                          'last_message': 'Memulai percakapan dengan $ukmName',
                                                          'last_message_at': DateTime.now().toIso8601String(),
                                                          'status': 'bot',
                                                          'unread_count': 0,
                                                        })
                                                        .select()
                                                        .single();

                                                    if (dialogContext.mounted) {
                                                      Navigator.pop(dialogContext, inserted);
                                                    }
                                                  } catch (e) {
                                                    if (!dialogContext.mounted) return;
                                                    setModalState(() {
                                                      isOpening = false;
                                                      errorMessage = 'Gagal membuka room: $e';
                                                    });
                                                  }
                                                },
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 160),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 13,
                                              vertical: 14,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? _accent.withValues(alpha: .20)
                                                  : Colors.transparent,
                                              borderRadius: BorderRadius.circular(13),
                                              border: isSelected
                                                  ? Border.all(
                                                      color: _accent.withValues(alpha: .45),
                                                    )
                                                  : null,
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 19,
                                                  height: 19,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: isSelected
                                                          ? const Color(0xFFC6A5FF)
                                                          : Colors.white.withValues(alpha: .42),
                                                      width: 1.7,
                                                    ),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: isSelected
                                                      ? Container(
                                                          width: 9,
                                                          height: 9,
                                                          decoration: const BoxDecoration(
                                                            color: Color(0xFFC6A5FF),
                                                            shape: BoxShape.circle,
                                                          ),
                                                        )
                                                      : null,
                                                ),
                                                const SizedBox(width: 15),
                                                Expanded(
                                                  child: Text(
                                                    ukmName,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: isSelected
                                                          ? FontWeight.w800
                                                          : FontWeight.w500,
                                                      color: isSelected
                                                          ? Colors.white
                                                          : Colors.white.withValues(alpha: .86),
                                                    ),
                                                  ),
                                                ),
                                                if (isSelected)
                                                  const Icon(
                                                    Icons.check_rounded,
                                                    color: Color(0xFFC6A5FF),
                                                    size: 19,
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (roomResult != null && mounted) {
      await _openChatRoom(roomResult);
    }
  }

  Future<void> _openChatRoom(Map<String, dynamic> room) async {
    final roomId = (room['id'] ?? '').toString().trim();
    if (roomId.isEmpty) return;

    if (widget.isOrganizer && _toInt(room['unread_count']) > 0) {
      try {
        await Supabase.instance.client
            .from('conversations')
            .update({'unread_count': 0})
            .eq('id', roomId);
      } catch (error) {
        debugPrint('Gagal memperbarui status unread room: $error');
      }
    }

    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (roomContext) => Scaffold(
          body: SafeArea(
            child: SharedMessagesScreen(
              isOrganizer: widget.isOrganizer,
              conversationId: roomId,
              roomTitle: widget.isOrganizer
                  ? '${room['client_name'] ?? 'Pengunjung'} • ${room['topic'] ?? 'UKM'}'
                  : (room['topic'] ?? 'Voca-TechXpo Support').toString(),
              onBack: () => Navigator.of(roomContext).pop(),
            ),
          ),
        ),
      ),
    );
  }

  String _formatRoomTime(String? isoString) {
    if (isoString == null) return '';
    final dt = DateTime.tryParse(isoString)?.toLocal();
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.day}/${dt.month}';
  }

  Widget _orb(double size, Color color) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 42, sigmaY: 42),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .20),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Widget _glassSurface({
    required Widget child,
    EdgeInsets padding = EdgeInsets.zero,
    double radius = 22,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: .78),
                const Color(0xFFF0EDFF).withValues(alpha: .62),
              ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: Colors.white.withValues(alpha: .92),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: _purple.withValues(alpha: .075),
                blurRadius: 24,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _roomCard(Map<String, dynamic> room) {
    final clientName = (room['client_name'] ?? 'Pengunjung').toString();
    final topic = (room['topic'] ?? 'UKM').toString();
    final lastMessage = (room['last_message'] ?? 'Belum ada pesan').toString();
    final status = (room['status'] ?? 'bot').toString().toLowerCase();
    final needsOrganizer = status == 'organizer' || status == 'human';
    final unread = _toInt(room['unread_count']);
    final title = widget.isOrganizer ? '$clientName • $topic' : topic;
    final initial = widget.isOrganizer
        ? (clientName.isNotEmpty ? clientName[0].toUpperCase() : 'P')
        : (topic.isNotEmpty ? topic[0].toUpperCase() : 'U');

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 13, sigmaY: 13),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openChatRoom(room),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: unread > 0 && widget.isOrganizer
                      ? [
                          Colors.white.withValues(alpha: .92),
                          const Color(0xFFECE5FF).withValues(alpha: .88),
                        ]
                      : [
                          Colors.white.withValues(alpha: .76),
                          const Color(0xFFF0F4FF).withValues(alpha: .70),
                        ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: unread > 0 && widget.isOrganizer
                      ? _accent.withValues(alpha: .58)
                      : Colors.white.withValues(alpha: .95),
                  width: unread > 0 && widget.isOrganizer ? 1.5 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _purple.withValues(alpha: .065),
                    blurRadius: 17,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 49,
                    height: 49,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF9B78FF), Color(0xFF5578DE)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: _purple.withValues(alpha: .18),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF24183F),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _formatRoomTime(room['last_message_at']?.toString()),
                              style: const TextStyle(
                                color: Color(0xFF817895),
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                lastMessage,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: unread > 0 && widget.isOrganizer
                                      ? const Color(0xFF382858)
                                      : const Color(0xFF817895),
                                  fontSize: 10.5,
                                  fontWeight: unread > 0 && widget.isOrganizer
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            // Label status hanya untuk Inbox Organizer.
                            // Client cukup melihat UKM, pesan terakhir, dan waktu.
                            if (widget.isOrganizer)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: needsOrganizer
                                        ? const [
                                            Color(0xFFFFE7B8),
                                            Color(0xFFFFF2D5),
                                          ]
                                        : const [
                                            Color(0xFFE9E0FF),
                                            Color(0xFFE5EDFF),
                                          ],
                                  ),
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(
                                    color: needsOrganizer
                                        ? const Color(0xFFF0C978).withValues(alpha: .65)
                                        : _accent.withValues(alpha: .18),
                                  ),
                                ),
                                child: Text(
                                  needsOrganizer ? 'ORGANIZER' : 'AI ASSISTANT',
                                  style: TextStyle(
                                    color: needsOrganizer
                                        ? const Color(0xFF98600C)
                                        : _purple,
                                    fontSize: 7.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: .25,
                                  ),
                                ),
                              ),
                            if (widget.isOrganizer && unread > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                constraints: const BoxConstraints(minWidth: 22),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [Color(0xFF9B78FF), Color(0xFF5A62D6)],
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$unread',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF9A8EAE),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyRooms() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE9DEFF), Color(0xFFDDEAFF)],
                ),
                borderRadius: BorderRadius.circular(23),
              ),
              child: const Icon(
                Icons.mark_chat_unread_rounded,
                color: _purple,
                size: 31,
              ),
            ),
            const SizedBox(height: 13),
            Text(
              widget.isOrganizer
                  ? 'Belum ada room untuk $_organizerUkm.'
                  : 'Belum ada percakapan dengan UKM.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF2A2042),
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              widget.isOrganizer
                  ? 'Pesan dari Client yang memilih UKM $_organizerUkm akan muncul di inbox ini.'
                  : 'Pilih UKM untuk memulai percakapan baru. Chat akan diteruskan ke Organizer UKM yang kamu pilih.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF817895),
                fontSize: 10.5,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 760;
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF7F4FF),
            Color(0xFFEEF3FF),
            Color(0xFFFAF8FF),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -80,
            child: _orb(220, const Color(0xFF9B7BFF)),
          ),
          Positioned(
            bottom: -95,
            left: -95,
            child: _orb(235, const Color(0xFF74A8FF)),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(isDesktop ? 24 : 13),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _glassSurface(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        radius: 22,
                        child: Row(
                          children: [
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: widget.onBack ??
                                    () => Navigator.of(context).maybePop(),
                                child: Container(
                                  width: 43,
                                  height: 43,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFE9DEFF),
                                        Color(0xFFDDE9FF),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.arrow_back_rounded,
                                    color: _purple,
                                    size: 21,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 43,
                              height: 43,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF9C72FF),
                                    Color(0xFF526EDB),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.forum_rounded,
                                color: Colors.white,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.isOrganizer
                                        ? 'Inbox Pesan Masuk'
                                        : 'Ruang Percakapan',
                                    style: const TextStyle(
                                      color: Color(0xFF24183F),
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    widget.isOrganizer
                                        ? (_organizerUkm.isEmpty
                                            ? 'Inbox percakapan UKM Organizer.'
                                            : 'Inbox khusus $_organizerUkm • pesan dari Client.')
                                        : 'Pilih room UKM untuk menghubungi Organizer yang sesuai.',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF817895),
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!widget.isOrganizer)
                              FilledButton.icon(
                                onPressed: _showSelectUkmDialog,
                                icon: const Icon(Icons.tune_rounded, size: 16),
                                label: const Text(
                                  'Pilih UKM',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10,
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _purple,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 13),
                      _glassSurface(
                        padding: const EdgeInsets.all(13),
                        radius: 20,
                        child: Column(
                          children: [
                            TextField(
                              controller: _searchController,
                              onChanged: (value) => setState(
                                () => _searchQuery = value.trim().toLowerCase(),
                              ),
                              decoration: InputDecoration(
                                hintText: widget.isOrganizer
                                    ? 'Cari nama pengunjung atau UKM...'
                                    : 'Cari nama UKM atau isi pesan...',
                                hintStyle: const TextStyle(
                                  color: Color(0xFF978DA8),
                                  fontSize: 11,
                                ),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: _purple,
                                  size: 19,
                                ),
                                filled: true,
                                fillColor: Colors.white.withValues(alpha: .62),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: _accent.withValues(alpha: .12),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: _accent.withValues(alpha: .12),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: _accent,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: (widget.isOrganizer
                                  ? ['Semua', 'Belum dibaca', 'Organizer', 'AI']
                                  : ['Semua', 'Belum dibaca']).map((filter) {
                                final active = _selectedFilter == filter;
                                final label = filter == 'Belum dibaca'
                                    ? 'Belum Dibaca'
                                    : filter == 'Organizer'
                                        ? 'Butuh Organizer'
                                        : filter == 'AI'
                                            ? 'AI Assistant'
                                            : 'Semua Room';
                                return Padding(
                                  padding: const EdgeInsets.only(right: 7),
                                  child: ChoiceChip(
                                    label: Text(
                                      label,
                                      style: TextStyle(
                                        color: active
                                            ? Colors.white
                                            : _purple,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    selected: active,
                                    selectedColor: _purple,
                                    backgroundColor: Colors.white.withValues(alpha: .68),
                                    side: BorderSide(
                                      color: active
                                          ? _purple
                                          : _accent.withValues(alpha: .14),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    onSelected: (_) => setState(
                                      () => _selectedFilter = filter,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 13),
                      Expanded(
                        child: _glassSurface(
                          radius: 23,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                          child: StreamBuilder<List<Map<String, dynamic>>>(
                            stream: _roomsStream,
                            builder: (context, snapshot) {
                              if (widget.isOrganizer && _organizerProfileLoading) {
                                return const Center(
                                  child: CircularProgressIndicator(
                                    color: _accent,
                                    strokeWidth: 2.5,
                                  ),
                                );
                              }

                              if (widget.isOrganizer && _organizerUkm.isEmpty) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(22),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.storefront_outlined,
                                          color: _purple,
                                          size: 38,
                                        ),
                                        const SizedBox(height: 12),
                                        const Text(
                                          'UKM Organizer belum tersedia',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Color(0xFF2A2042),
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(height: 7),
                                        Text(
                                          _organizerProfileError ??
                                              'Pastikan profil Organizer memiliki UKM yang dipilih saat pendaftaran.',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Color(0xFF817895),
                                            fontSize: 10.5,
                                            height: 1.45,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        OutlinedButton.icon(
                                          onPressed: () {
                                            setState(() {
                                              _organizerProfileLoading = true;
                                              _organizerProfileError = null;
                                            });
                                            _loadOrganizerUkm();
                                          },
                                          icon: const Icon(Icons.refresh_rounded, size: 16),
                                          label: const Text('Coba lagi'),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }

                              if (snapshot.connectionState ==
                                      ConnectionState.waiting &&
                                  !snapshot.hasData) {
                                return const Center(
                                  child: CircularProgressIndicator(
                                    color: _accent,
                                    strokeWidth: 2.5,
                                  ),
                                );
                              }
                              if (snapshot.hasError) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Text(
                                      'Gagal memuat daftar room: ${snapshot.error}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xFF796F91),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                );
                              }

                              // Client hanya melihat room milik akunnya.
                              // Organizer hanya melihat room dengan topic yang
                              // sama dengan UKM pada profil Organizer.
                              final allRooms = snapshot.data ??
                                  <Map<String, dynamic>>[];
                              var rooms = allRooms.toList();

                              if (widget.isOrganizer) {
                                final organizerUkmKey = _normalizeUkm(_organizerUkm);
                                rooms = rooms.where((room) {
                                  return _normalizeUkm(room['topic']) == organizerUkmKey;
                                }).toList();
                              } else {
                                if (currentUserId == null) {
                                  rooms = <Map<String, dynamic>>[];
                                } else {
                                  rooms = rooms.where((room) {
                                    final ownerId = (room['client_id'] ??
                                            room['user_id'] ??
                                            '')
                                        .toString();
                                    return ownerId == currentUserId;
                                  }).toList();
                                }
                              }

                              // Satukan room duplikat untuk pasangan Client + UKM.
                              // Room terbaru dipakai agar percakapan lama tidak muncul berulang.
                              rooms = _deduplicateRooms(rooms);

                              final organizerStatuses = {'organizer', 'human'};
                              if (_selectedFilter == 'Belum dibaca') {
                                rooms = rooms.where((room) {
                                  return _toInt(room['unread_count']) > 0;
                                }).toList();
                              } else if (_selectedFilter == 'Organizer') {
                                rooms = rooms.where((room) {
                                  final status = (room['status'] ?? '')
                                      .toString()
                                      .toLowerCase();
                                  return organizerStatuses.contains(status);
                                }).toList();
                              } else if (_selectedFilter == 'AI') {
                                rooms = rooms.where((room) {
                                  final status = (room['status'] ?? 'bot')
                                      .toString()
                                      .toLowerCase();
                                  return !organizerStatuses.contains(status);
                                }).toList();
                              }

                              if (_searchQuery.isNotEmpty) {
                                rooms = rooms.where((room) {
                                  final name = (room['client_name'] ?? '')
                                      .toString()
                                      .toLowerCase();
                                  final topic = (room['topic'] ?? '')
                                      .toString()
                                      .toLowerCase();
                                  final lastMessage =
                                      (room['last_message'] ?? '')
                                          .toString()
                                          .toLowerCase();
                                  return name.contains(_searchQuery) ||
                                      topic.contains(_searchQuery) ||
                                      lastMessage.contains(_searchQuery);
                                }).toList();
                              }

                              if (rooms.isEmpty) return _emptyRooms();

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      4,
                                      1,
                                      4,
                                      11,
                                    ),
                                    child: Row(
                                      children: [
                                        const Text(
                                          'Daftar Room Percakapan',
                                          style: TextStyle(
                                            color: Color(0xFF2A2042),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _accent.withValues(alpha: .11),
                                            borderRadius: BorderRadius.circular(30),
                                          ),
                                          child: Text(
                                            '${rooms.length} room',
                                            style: const TextStyle(
                                              color: _purple,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: ListView.separated(
                                      itemCount: rooms.length,
                                      padding: const EdgeInsets.only(bottom: 5),
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 9),
                                      itemBuilder: (context, index) =>
                                          _roomCard(rooms[index]),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'VOCA-TECHXPO  •  CHAT REAL-TIME',
                          style: TextStyle(
                            color: _purple.withValues(alpha: .52),
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: .9,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
