import 'dart:ui';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/chat_message.dart';
import '../../services/chat_service.dart';

class SharedMessagesScreen extends StatefulWidget {
  final bool isOrganizer;
  final VoidCallback? onBack;
  final String conversationId;
  final String roomTitle;

  const SharedMessagesScreen({
    super.key,
    required this.isOrganizer,
    this.onBack,
    required this.conversationId,
    this.roomTitle = 'Voca-TechXpo Support',
  });

  @override
  State<SharedMessagesScreen> createState() => _SharedMessagesScreenState();
}

class _SharedMessagesScreenState extends State<SharedMessagesScreen> {
  static const Color _purple = Color(0xFF581C87);
  static const Color _accent = Color(0xFF8B5CF6);

  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _organizerRequested = false;
  bool _satisfied = false;
  bool _isSwitchingOrganizer = false;
  bool _isSwitchingAi = false;

  Uint8List? _selectedImageBytes;
  String? _selectedFileName;
  bool _isSendingMessage = false;

  @override
  void initState() {
    super.initState();
    _checkConversationStatus();
    if (widget.isOrganizer) {
      _chatService.markUserMessagesAsRead(widget.conversationId);
    }
  }

  Future<void> _checkConversationStatus() async {
    try {
      final res = await Supabase.instance.client
          .from('conversations')
          .select('status')
          .eq('id', widget.conversationId)
          .maybeSingle();
      if (res != null &&
          (res['status'] == 'organizer' || res['status'] == 'human') &&
          mounted) {
        setState(() => _organizerRequested = true);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final List<PlatformFile> files = await FilePicker.pickFiles(
        type: FileType.image,
      );

      if (!mounted || files.isEmpty) return;

      final PlatformFile file = files.first;
      final Uint8List bytes = await file.readAsBytes();

      if (!mounted) return;
      setState(() {
        _selectedImageBytes = bytes;
        _selectedFileName = file.name;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih gambar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _clearSelectedImage() {
    setState(() {
      _selectedImageBytes = null;
      _selectedFileName = null;
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    final imageBytes = _selectedImageBytes;
    if ((text.isEmpty && imageBytes == null) ||
        _isSendingMessage ||
        _isSwitchingOrganizer ||
        _isSwitchingAi) {
      return;
    }

    final rawFileName = _selectedFileName ?? 'image.png';
    setState(() => _isSendingMessage = true);

    try {
      String? uploadedImageUrl;

      if (imageBytes != null) {
        final ext = rawFileName.contains('.')
            ? rawFileName.split('.').last.toLowerCase()
            : 'png';
        final mimeType = (ext == 'jpg' || ext == 'jpeg')
            ? 'image/jpeg'
            : 'image/$ext';
        final uniqueName =
            '${DateTime.now().millisecondsSinceEpoch}_${widget.isOrganizer ? 'org' : 'user'}.$ext';
        final filePath = '${widget.conversationId}/$uniqueName';

        await Supabase.instance.client.storage.from('chat_images').uploadBinary(
          filePath,
          imageBytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );

        uploadedImageUrl = Supabase.instance.client.storage
            .from('chat_images')
            .getPublicUrl(filePath);
      }

      await _chatService.sendMessage(
        conversationId: widget.conversationId,
        message: text,
        senderType: widget.isOrganizer ? 'organizer' : 'user',
        imageUrl: uploadedImageUrl,
      );

      if (!mounted) return;
      _messageController.clear();
      _clearSelectedImage();
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pesan gagal dikirim: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingMessage = false);
    }
  }

  Future<void> _connectToOrganizer() async {
    if (_isSwitchingOrganizer || _organizerRequested) return;
    setState(() => _isSwitchingOrganizer = true);

    final success = await _chatService.switchToOrganizer(widget.conversationId);
    if (!mounted) return;

    setState(() {
      _isSwitchingOrganizer = false;
      _organizerRequested = success;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Pesan sudah diteruskan ke Organizer UKM ini.'
              : 'Pesan belum berhasil diteruskan. Coba lagi.',
        ),
        backgroundColor: success ? const Color(0xFF15803D) : Colors.redAccent,
      ),
    );
    if (success) _scrollToBottom();
  }

  Future<void> _switchBackToAi() async {
    if (_isSwitchingAi) return;
    setState(() => _isSwitchingAi = true);

    final success = await _chatService.switchToAi(widget.conversationId);
    if (!mounted) return;

    setState(() {
      _isSwitchingAi = false;
      if (success) {
        _organizerRequested = false;
        _satisfied = false;
      }
    });

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum berhasil kembali ke Voca-Bot AI. Coba lagi.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } else {
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 250), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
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

  Widget _glassCard({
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
                Colors.white.withValues(alpha: .76),
                const Color(0xFFF0EDFF).withValues(alpha: .58),
              ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: .92), width: 1.1),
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

  Widget _buildChatBubble(List<ChatMessage> messages, int index, bool isDesktop) {
    final msg = messages[index];
    final isUser = msg.senderType == 'user';
    final isBot = msg.senderType == 'bot';
    final isOrganizerMsg = msg.senderType == 'organizer';
    final isMe = widget.isOrganizer ? isOrganizerMsg : isUser;

    int lastTakeover = -1;
    int lastReturnAi = -1;
    for (int i = 0; i < index; i++) {
      if (messages[i].senderType == 'bot') {
        if (messages[i].message.contains('dialihkan ke Organizer')) {
          lastTakeover = i;
        } else if (messages[i].message.contains('dikembalikan ke Voca-Bot AI')) {
          lastReturnAi = i;
        }
      }
    }

    final isOrganizerChatMsg = isUser &&
        (lastTakeover > lastReturnAi ||
            (lastTakeover == -1 && lastReturnAi == -1 && _organizerRequested));
    final hasOrganizerReplyAfter = messages
        .sublist(index + 1)
        .any((item) => item.senderType == 'organizer');
    final isSeenOrReplied = msg.isRead || hasOrganizerReplyAfter;

    final bubbleGradient = isMe
        ? const [Color(0xFF8B5CF6), Color(0xFF6536C7), Color(0xFF432080)]
        : (isOrganizerMsg
            ? const [Color(0xFFEAF0FF), Color(0xFFEDE8FF)]
            : [Colors.white.withValues(alpha: .82), const Color(0xFFF2F5FF).withValues(alpha: .76)]);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * (isDesktop ? .48 : .80),
        ),
        margin: const EdgeInsets.only(bottom: 11),
        child: ClipRRect(
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(19),
            topRight: const Radius.circular(19),
            bottomLeft: Radius.circular(isMe ? 19 : 5),
            bottomRight: Radius.circular(isMe ? 5 : 19),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 13, sigmaY: 13),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: bubbleGradient,
                ),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(19),
                  topRight: const Radius.circular(19),
                  bottomLeft: Radius.circular(isMe ? 19 : 5),
                  bottomRight: Radius.circular(isMe ? 5 : 19),
                ),
                border: Border.all(
                  color: isMe
                      ? Colors.white.withValues(alpha: .24)
                      : _accent.withValues(alpha: .15),
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isMe ? _purple : const Color(0xFF6477B8)).withValues(alpha: .10),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMe) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isOrganizerMsg
                              ? Icons.support_agent_rounded
                              : (isBot ? Icons.auto_awesome_rounded : Icons.person_rounded),
                          size: 13,
                          color: isOrganizerMsg ? const Color(0xFF3159B8) : _purple,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isOrganizerMsg ? 'Organizer' : (isUser ? 'Pengunjung' : 'Voca-Bot AI'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: isOrganizerMsg ? const Color(0xFF3159B8) : _purple,
                            letterSpacing: .15,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                  ],
                  if (msg.imageUrl != null && msg.imageUrl!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Image.network(
                        msg.imageUrl!,
                        width: 230,
                        height: 170,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 230,
                          height: 90,
                          alignment: Alignment.center,
                          color: Colors.black.withValues(alpha: .06),
                          child: const Text('[Gambar tidak dapat dimuat]'),
                        ),
                      ),
                    ),
                    if (msg.message.isNotEmpty) const SizedBox(height: 8),
                  ],
                  if (msg.message.isNotEmpty)
                    Text(
                      msg.message,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: isMe ? Colors.white : const Color(0xFF261B42),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(msg.createdAt),
                        style: TextStyle(
                          fontSize: 9.5,
                          color: isMe ? Colors.white.withValues(alpha: .74) : const Color(0xFF827895),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (isOrganizerChatMsg) ...[
                        const SizedBox(width: 4),
                        Icon(
                          isSeenOrReplied ? Icons.done_all_rounded : Icons.check_rounded,
                          size: 14,
                          color: isSeenOrReplied
                              ? const Color(0xFF38BDF8)
                              : (isMe ? Colors.white70 : const Color(0xFF827895)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return _glassCard(
      radius: 21,
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFE8DDFF), Color(0xFFDCE8FF)]),
              borderRadius: BorderRadius.circular(15),
            ),
            child: IconButton(
              onPressed: (_isSendingMessage || _isSwitchingOrganizer || _isSwitchingAi)
                  ? null
                  : _pickImage,
              tooltip: 'Lampirkan gambar / bukti transfer',
              icon: const Icon(Icons.add_photo_alternate_rounded, color: _purple, size: 21),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: _messageController,
              readOnly: _isSendingMessage || _isSwitchingOrganizer || _isSwitchingAi,
              minLines: 1,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: widget.isOrganizer
                    ? 'Tulis balasan untuk pengunjung...'
                    : 'Tulis pesan tentang event atau booth...',
                hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF9189A3)),
                filled: true,
                fillColor: Colors.white.withValues(alpha: .58),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: .8)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: _accent.withValues(alpha: .12)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: const BorderSide(color: _accent, width: 1.3),
                ),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF9A72FF), Color(0xFF5D35C2), Color(0xFF3F64C8)],
              ),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: _purple.withValues(alpha: .24), blurRadius: 13, offset: const Offset(0, 5))],
            ),
            child: IconButton(
              onPressed: (_isSendingMessage || _isSwitchingOrganizer || _isSwitchingAi)
                  ? null
                  : _sendMessage,
              tooltip: 'Kirim pesan',
              icon: _isSendingMessage
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.send_rounded, color: Colors.white, size: 19),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 760;
    final pagePadding = isDesktop ? 24.0 : 13.0;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7F4FF), Color(0xFFEEF3FF), Color(0xFFF9F7FF)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(top: -85, right: -80, child: _orb(230, const Color(0xFF9B7BFF))),
          Positioned(bottom: -100, left: -90, child: _orb(250, const Color(0xFF74A8FF))),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(pagePadding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _glassCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        radius: 22,
                        child: Row(
                          children: [
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: widget.onBack ?? () => Navigator.of(context).maybePop(),
                                child: Container(
                                  width: 43,
                                  height: 43,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [Color(0xFFE9DEFF), Color(0xFFDDE9FF)]),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.arrow_back_rounded, color: _purple, size: 21),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 43,
                              height: 43,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [Color(0xFF9C72FF), Color(0xFF526EDB)]),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.forum_rounded, color: Colors.white, size: 21),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.roomTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF24183F)),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    widget.isOrganizer ? 'Inbox pesan pengunjung' : 'Bantuan AI dan komunikasi dengan organizer',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF817895)),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xFF22C55E).withValues(alpha: .10),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: .20)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.circle, size: 7, color: Color(0xFF22A06B)),
                                  SizedBox(width: 6),
                                  Text('AKTIF', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w900, color: Color(0xFF16865A), letterSpacing: .6)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 13),
                      Expanded(
                        child: _glassCard(
                          radius: 25,
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(17, 13, 17, 12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(colors: [Color(0xFFE8DDFF), Color(0xFFDDEAFF)]),
                                        borderRadius: BorderRadius.circular(13),
                                      ),
                                      child: const Icon(Icons.support_agent_rounded, color: _purple, size: 21),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.roomTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 12.5,
                                              color: Color(0xFF2A2042),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            'AI Assistant  •  Organizer',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF817895),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.lock_outline_rounded, size: 14, color: Color(0xFF9186A5)),
                                    const SizedBox(width: 5),
                                    const Text('Private chat', style: TextStyle(fontSize: 9, color: Color(0xFF817895), fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: _purple.withValues(alpha: .09)),
                              Expanded(
                                child: StreamBuilder<List<ChatMessage>>(
                                  stream: _chatService.streamMessages(widget.conversationId),
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState == ConnectionState.waiting) {
                                      return const Center(child: CircularProgressIndicator(color: _accent, strokeWidth: 2.5));
                                    }
                                    if (snapshot.hasError) {
                                      return Center(
                                        child: Padding(
                                          padding: const EdgeInsets.all(24),
                                          child: Text('Gagal memuat pesan: ${snapshot.error}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF796F91), fontSize: 12)),
                                        ),
                                      );
                                    }
                                    final messages = snapshot.data ?? <ChatMessage>[];
                                    if (widget.isOrganizer && messages.any((m) => m.senderType == 'user' && !m.isRead)) {
                                      _chatService.markUserMessagesAsRead(widget.conversationId);
                                    }
                                    if (messages.isEmpty) {
                                      return Center(
                                        child: Padding(
                                          padding: const EdgeInsets.all(28),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 62,
                                                height: 62,
                                                decoration: BoxDecoration(
                                                  gradient: const LinearGradient(colors: [Color(0xFFE8DDFF), Color(0xFFDDEAFF)]),
                                                  borderRadius: BorderRadius.circular(22),
                                                ),
                                                child: const Icon(Icons.forum_outlined, color: _purple, size: 30),
                                              ),
                                              const SizedBox(height: 12),
                                              Text(
                                                widget.isOrganizer ? 'Belum ada pesan pada percakapan ini.' : 'Halo! 👋 Tanyakan apa saja seputar event, jadwal, atau booth kepada Voca-Bot AI.',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF7C718F)),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }
                                    return ListView.builder(
                                      controller: _scrollController,
                                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                                      itemCount: messages.length,
                                      itemBuilder: (context, index) => _buildChatBubble(messages, index, isDesktop),
                                    );
                                  },
                                ),
                              ),
                              if (!widget.isOrganizer && !_organizerRequested && !_satisfied)
                                Container(
                                  margin: const EdgeInsets.fromLTRB(13, 3, 13, 9),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: [Colors.white.withValues(alpha: .62), const Color(0xFFEDE8FF).withValues(alpha: .55)]),
                                    borderRadius: BorderRadius.circular(17),
                                    border: Border.all(color: Colors.white.withValues(alpha: .9)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Apakah jawaban ini membantu?', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF302448))),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 7,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () {
                                              setState(() => _satisfied = true);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('Terima kasih! Senang jawaban AI membantu.'), duration: Duration(seconds: 2)),
                                              );
                                            },
                                            icon: const Icon(Icons.thumb_up_outlined, size: 15),
                                            label: const Text('Puas', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                            style: OutlinedButton.styleFrom(foregroundColor: _purple, side: BorderSide(color: _accent.withValues(alpha: .35)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                                          ),
                                          FilledButton.icon(
                                            onPressed: _isSwitchingOrganizer ? null : _connectToOrganizer,
                                            icon: _isSwitchingOrganizer
                                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                                : const Icon(Icons.support_agent_rounded, size: 16),
                                            label: const Text('Chat Organizer', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                            style: FilledButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              if (!widget.isOrganizer && _organizerRequested)
                                Container(
                                  margin: const EdgeInsets.fromLTRB(13, 3, 13, 9),
                                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [Color(0xFFE8F2FF), Color(0xFFEDE8FF)]),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(color: const Color(0xFFB9CCFF).withValues(alpha: .7)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.support_agent_rounded, size: 18, color: Color(0xFF3159B8)),
                                      const SizedBox(width: 8),
                                      const Expanded(child: Text('Terhubung dengan Organizer', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF3159B8)))),
                                      TextButton.icon(
                                        onPressed: _isSwitchingAi ? null : _switchBackToAi,
                                        icon: const Icon(Icons.smart_toy_outlined, size: 15),
                                        label: Text(_isSwitchingAi ? 'Memproses...' : 'Kembali ke AI', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                                        style: TextButton.styleFrom(foregroundColor: _purple, backgroundColor: Colors.white.withValues(alpha: .75), padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                                      ),
                                    ],
                                  ),
                                ),
                              if (_selectedImageBytes != null)
                                Container(
                                  margin: const EdgeInsets.fromLTRB(13, 0, 13, 8),
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .65),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: _accent.withValues(alpha: .18)),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(_selectedImageBytes!, width: 49, height: 49, fit: BoxFit.cover)),
                                      const SizedBox(width: 10),
                                      Expanded(child: Text(_selectedFileName ?? 'Gambar terpilih', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF302448), fontWeight: FontWeight.w700))),
                                      IconButton(onPressed: _clearSelectedImage, icon: const Icon(Icons.close_rounded, size: 18, color: _purple)),
                                    ],
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                                child: _buildComposer(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'TERHUBUNG REAL-TIME  •  SUPABASE & GROQ AI',
                          style: TextStyle(fontSize: 8, color: _purple.withValues(alpha: .55), fontWeight: FontWeight.w800, letterSpacing: .8),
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