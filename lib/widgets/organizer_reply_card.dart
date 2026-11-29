import 'package:flutter/material.dart';

class OrganizerReplyCard extends StatefulWidget {
  final String clientName;
  final String reviewText;
  final String? existingReply;
  final int rating;
  final String eventName;
  final bool isLoading;
  final Future<void> Function(String reply)? onSubmit;

  const OrganizerReplyCard({
    super.key,
    required this.clientName,
    required this.reviewText,
    required this.rating,
    required this.eventName,
    this.existingReply,
    this.isLoading = false,
    this.onSubmit,
  });

  static const Color primaryPurple = Color(0xFF581C87);
  static const Color darkPurple = Color(0xFF2E1065);

  @override
  State<OrganizerReplyCard> createState() =>
      _OrganizerReplyCardState();
}

class _OrganizerReplyCardState extends State<OrganizerReplyCard> {
  final TextEditingController _replyController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _isEditing = false;

  bool get _hasReply =>
      widget.existingReply != null &&
      widget.existingReply!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _replyController.text = widget.existingReply ?? '';
  }

  @override
  void didUpdateWidget(covariant OrganizerReplyCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.existingReply != widget.existingReply) {
      _replyController.text = widget.existingReply ?? '';
      _isEditing = false;
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submitReply() async {
    final reply = _replyController.text.trim();

    if (reply.isEmpty || widget.onSubmit == null || widget.isLoading) {
      return;
    }

    await widget.onSubmit!(reply);

    if (!mounted) return;

    setState(() {
      _isEditing = false;
    });
  }

  void _cancelEditing() {
    setState(() {
      _replyController.text = widget.existingReply ?? '';
      _isEditing = false;
    });
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE9E2F3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Informasi event.
          Text(
            widget.eventName,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.grey,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),

          // Nama Client dan rating.
          Row(
            children: [
              const CircleAvatar(
                radius: 19,
                backgroundColor: Color(0xFFEDE9FE),
                child: Icon(
                  Icons.person,
                  color: OrganizerReplyCard.primaryPurple,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.clientName,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? Colors.white
                        : OrganizerReplyCard.darkPurple,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFFFB800),
                    size: 19,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${widget.rating}/5',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? Colors.white70
                          : OrganizerReplyCard.darkPurple,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Isi ulasan Client.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: isDark ? Colors.black12 : const Color(0xFFF8F7FC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              widget.reviewText,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: isDark ? Colors.white70 : const Color(0xFF475569),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Label balasan.
          Row(
            children: [
              const Icon(
                Icons.storefront_rounded,
                color: OrganizerReplyCard.primaryPurple,
                size: 18,
              ),
              const SizedBox(width: 7),
              Text(
                'Balasan Organizer',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : OrganizerReplyCard.darkPurple,
                ),
              ),
              const Spacer(),
              if (_hasReply && !_isEditing)
                TextButton(
                  onPressed: widget.isLoading
                      ? null
                      : () {
                          setState(() {
                            _isEditing = true;
                          });
                          _focusNode.requestFocus();
                        },
                  child: const Text(
                    'Edit Balasan',
                    style: TextStyle(
                      color: OrganizerReplyCard.primaryPurple,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Input balasan atau balasan yang sudah ada.
          if (!_hasReply || _isEditing) ...[
            TextField(
              controller: _replyController,
              focusNode: _focusNode,
              enabled: !widget.isLoading,
              maxLines: 4,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Tulis balasan untuk ulasan Client...',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
                filled: true,
                fillColor:
                    isDark ? Colors.black12 : const Color(0xFFFAFAFC),
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFFE9E2F3),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFFE9E2F3),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: OrganizerReplyCard.primaryPurple,
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_isEditing)
                  TextButton(
                    onPressed: widget.isLoading ? null : _cancelEditing,
                    child: const Text(
                      'Batal',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: widget.isLoading ? null : _submitReply,
                  icon: widget.isLoading
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 16),
                  label: Text(
                    widget.isLoading ? 'Mengirim...' : 'Kirim Balasan',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: OrganizerReplyCard.primaryPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? OrganizerReplyCard.primaryPurple.withValues(alpha: 0.18)
                    : const Color(0xFFF5F0FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: OrganizerReplyCard.primaryPurple.withValues(
                    alpha: 0.15,
                  ),
                ),
              ),
              child: Text(
                widget.existingReply!,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: isDark ? Colors.white70 : OrganizerReplyCard.darkPurple,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
