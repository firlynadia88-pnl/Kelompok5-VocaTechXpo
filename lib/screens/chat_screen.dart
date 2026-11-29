import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';
import '../services/chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;

  const ChatScreen({
    super.key,
    required this.conversationId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _controller = TextEditingController();

  PlatformFile? _selectedFile;
  Uint8List? _selectedImageBytes;
  bool _isUploading = false;
  bool _isSwitching = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      // file_picker 12+ mengembalikan List<PlatformFile>, bukan FilePickerResult.
      final List<PlatformFile> files = await FilePicker.pickFiles(
        type: FileType.image,
      );

      if (!mounted || files.isEmpty) return;

      final PlatformFile selected = files.first;
      final Uint8List bytes = await selected.readAsBytes();

      if (!mounted) return;

      setState(() {
        _selectedFile = selected;
        _selectedImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih gambar: $e')),
      );
    }
  }

  void _cancelImageSelection() {
    setState(() {
      _selectedFile = null;
      _selectedImageBytes = null;
    });
  }

  String _contentTypeFromExtension(String? extension) {
    switch ((extension ?? '').toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'heic':
        return 'image/heic';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _sendMessage() async {
    final String text = _controller.text.trim();
    final Uint8List? imageBytes = _selectedImageBytes;

    if (text.isEmpty && imageBytes == null) return;
    if (_isUploading) return;

    setState(() {
      _isUploading = true;
    });

    try {
      String? imageUrl;

      if (imageBytes != null && _selectedFile != null) {
        final String extension =
            (_selectedFile!.extension ?? 'jpg').toLowerCase();
        final String fileName =
            '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(100000)}.$extension';

        await Supabase.instance.client.storage
            .from('chat_images')
            .uploadBinary(
              fileName,
              imageBytes,
              fileOptions: FileOptions(
                contentType: _contentTypeFromExtension(extension),
                upsert: false,
              ),
            );

        imageUrl = Supabase.instance.client.storage
            .from('chat_images')
            .getPublicUrl(fileName);
      }

      await _chatService.sendMessage(
        conversationId: widget.conversationId,
        message: text,
        senderType: 'user',
        imageUrl: imageUrl,
      );

      if (!mounted) return;

      _controller.clear();
      setState(() {
        _selectedFile = null;
        _selectedImageBytes = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengirim pesan: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  Future<void> _connectToOrganizer() async {
    if (_isSwitching) return;

    setState(() {
      _isSwitching = true;
    });

    try {
      final bool success =
          await _chatService.switchToOrganizer(widget.conversationId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Percakapan dialihkan ke Organizer.'
                : 'Gagal menghubungi Organizer. Coba lagi.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSwitching = false;
        });
      }
    }
  }

  Widget _buildMessageImage(String imageUrl) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          imageUrl,
          width: 210,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const SizedBox(
              width: 210,
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            return const SizedBox(
              width: 210,
              height: 100,
              child: Center(child: Icon(Icons.broken_image)),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final bool isUser = msg.senderType == 'user';
    final bool isBot = msg.senderType == 'bot';
    final bool isOrganizer = msg.senderType == 'organizer';
    final colors = isUser
        ? const [Color(0xFF9874FF), Color(0xFF6639C9), Color(0xFF432080)]
        : (isOrganizer
            ? const [Color(0xFFE7EFFF), Color(0xFFECE7FF)]
            : [Colors.white.withValues(alpha: .83), const Color(0xFFF0F4FF).withValues(alpha: .76)]);
    final width = MediaQuery.sizeOf(context).width;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: width * .78),
        margin: const EdgeInsets.symmetric(vertical: 5),
        child: ClipRRect(
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(19),
            topRight: const Radius.circular(19),
            bottomLeft: Radius.circular(isUser ? 19 : 5),
            bottomRight: Radius.circular(isUser ? 5 : 19),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 13, sigmaY: 13),
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(19),
                  topRight: const Radius.circular(19),
                  bottomLeft: Radius.circular(isUser ? 19 : 5),
                  bottomRight: Radius.circular(isUser ? 5 : 19),
                ),
                border: Border.all(color: isUser ? Colors.white.withValues(alpha: .24) : const Color(0xFF8B5CF6).withValues(alpha: .16)),
                boxShadow: [BoxShadow(color: const Color(0xFF581C87).withValues(alpha: .09), blurRadius: 16, offset: const Offset(0, 6))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isUser)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(isBot ? Icons.auto_awesome_rounded : Icons.support_agent_rounded, color: const Color(0xFF6137B8), size: 13),
                          const SizedBox(width: 5),
                          Text(isBot ? 'Voca-Bot AI' : 'Organizer', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10.5, color: Color(0xFF6137B8))),
                        ],
                      ),
                    ),
                  if (msg.imageUrl != null && msg.imageUrl!.isNotEmpty) _buildMessageImage(msg.imageUrl!),
                  if (msg.message.isNotEmpty)
                    Text(msg.message, style: TextStyle(color: isUser ? Colors.white : const Color(0xFF261B42), fontSize: 13, height: 1.45, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 5),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${msg.createdAt.toLocal().hour.toString().padLeft(2, '0')}:${msg.createdAt.toLocal().minute.toString().padLeft(2, '0')}',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: isUser ? Colors.white70 : const Color(0xFF817895)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _glassSurface({required Widget child, EdgeInsets padding = EdgeInsets.zero, double radius = 22}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white.withValues(alpha: .78), const Color(0xFFF0EDFF).withValues(alpha: .58)]),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: .9)),
            boxShadow: [BoxShadow(color: const Color(0xFF581C87).withValues(alpha: .08), blurRadius: 22, offset: const Offset(0, 8))],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _orb(double size, Color color) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
      child: Container(width: size, height: size, decoration: BoxDecoration(color: color.withValues(alpha: .20), shape: BoxShape.circle)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F1FF),
      appBar: AppBar(
        title: const Text('Voca-TechXpo Support', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        foregroundColor: const Color(0xFF261B42),
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white.withValues(alpha: .93), const Color(0xFFECE8FF).withValues(alpha: .88)]),
            border: Border(bottom: BorderSide(color: const Color(0xFF8B5CF6).withValues(alpha: .12))),
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF7F4FF), Color(0xFFEEF3FF), Color(0xFFFAF8FF)])),
        child: Stack(
          children: [
            Positioned(top: -75, right: -80, child: _orb(220, const Color(0xFF9876FF))),
            Positioned(bottom: -95, left: -90, child: _orb(230, const Color(0xFF73A8FF))),
            SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(13, 12, 13, 8),
                      child: _glassSurface(
                        radius: 24,
                        child: StreamBuilder<List<ChatMessage>>(
                          stream: _chatService.streamMessages(widget.conversationId),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Color(0xFF8B5CF6)));
                            if (snapshot.hasError) {
                              return Center(child: Padding(padding: const EdgeInsets.all(22), child: Text('Gagal memuat pesan: ${snapshot.error}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF796F91), fontSize: 12))));
                            }
                            final messages = snapshot.data ?? <ChatMessage>[];
                            if (messages.isEmpty) {
                              return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Belum ada pesan. Mulai percakapan kamu di sini.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF817895), fontSize: 13))));
                            }
                            return ListView.builder(
                              padding: const EdgeInsets.fromLTRB(15, 16, 15, 16),
                              itemCount: messages.length,
                              itemBuilder: (context, index) => _buildMessageBubble(messages[index]),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 8),
                    child: _glassSurface(
                      radius: 19,
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                      child: Row(
                        children: [
                          const Expanded(child: Text('Butuh bantuan langsung dari panitia?', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF51456B)))),
                          FilledButton.icon(
                            onPressed: _isSwitching ? null : _connectToOrganizer,
                            icon: _isSwitching ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.support_agent_rounded, size: 16),
                            label: const Text('Chat Organizer', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6539C4), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_selectedImageBytes != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(15, 0, 15, 7),
                      child: _glassSurface(
                        radius: 16,
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(_selectedImageBytes!, height: 55, width: 55, fit: BoxFit.cover)),
                            const SizedBox(width: 10),
                            const Expanded(child: Text('Gambar siap dikirim', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF302448)))),
                            IconButton(onPressed: _cancelImageSelection, icon: const Icon(Icons.close_rounded, color: Color(0xFF6539C4))),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 13),
                    child: _glassSurface(
                      radius: 22,
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFE8DDFF), Color(0xFFDDEAFF)]), borderRadius: BorderRadius.circular(14)),
                            child: IconButton(onPressed: _isUploading ? null : _pickImage, tooltip: 'Lampirkan gambar', icon: const Icon(Icons.image_rounded, color: Color(0xFF6539C4))),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.newline,
                              decoration: InputDecoration(
                                hintText: 'Tulis pesan tentang event atau booth...',
                                hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF958CA5)),
                                filled: true,
                                fillColor: Colors.white.withValues(alpha: .62),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide.none),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide(color: const Color(0xFF8B5CF6).withValues(alpha: .13))),
                                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.2)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF9874FF), Color(0xFF6338C4), Color(0xFF3F65C8)]), shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0xFF581C87).withValues(alpha: .22), blurRadius: 12, offset: const Offset(0, 5))]),
                            child: IconButton(
                              onPressed: _isUploading ? null : _sendMessage,
                              tooltip: 'Kirim pesan',
                              icon: _isUploading ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, color: Colors.white, size: 19),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
