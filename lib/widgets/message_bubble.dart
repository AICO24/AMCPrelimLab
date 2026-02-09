import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import '../design_system.dart';
import '../services/voice_service.dart';

class ChatBubble extends StatefulWidget {
  final ChatMessage message;

  const ChatBubble({super.key, required this.message});

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble> {
  final VoiceService _voiceService = VoiceService();
  bool _isSpeaking = false;

  Future<void> _playMessage() async {
    if (_isSpeaking) {
      await _voiceService.stopSpeaking();
      setState(() => _isSpeaking = false);
    } else {
      setState(() => _isSpeaking = true);
      await _voiceService.speak(widget.message.text);
      setState(() => _isSpeaking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUser = widget.message.isUserMessage;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    // Ensure good contrast in dark mode: prefer surface for model messages
    final bg = isUser
      ? colorScheme.primary
      : (isDark ? colorScheme.surface : colorScheme.surfaceVariant);

    final txtColor = isUser
      ? colorScheme.onPrimary
      : (isDark ? colorScheme.onSurface : colorScheme.onSurfaceVariant);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(
          vertical: AppSpacing.small,
          horizontal: AppSpacing.regular,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.74,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppRadius.large),
            topRight: const Radius.circular(AppRadius.large),
            bottomLeft: isUser
                ? const Radius.circular(AppRadius.large)
                : const Radius.circular(AppRadius.small),
            bottomRight: isUser
                ? const Radius.circular(AppRadius.small)
                : const Radius.circular(AppRadius.large),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              spreadRadius: 1,
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.message.hasImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  widget.message.imageUrl!,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return SizedBox(
                      width: 160,
                      height: 120,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: progress.expectedTotalBytes != null
                              ? progress.cumulativeBytesLoaded / (progress.expectedTotalBytes ?? 1)
                              : null,
                        ),
                      ),
                    );
                  },
                  width: 160,
                  height: 120,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      if (widget.message.text.isNotEmpty)
                        Text(
                          widget.message.text,
                          style: AppTextStyles.bodyLarge.copyWith(color: txtColor, height: 1.28),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                              Text(
                                '${widget.message.timestamp.hour}:${widget.message.timestamp.minute.toString().padLeft(2, '0')}',
                                style: AppTextStyles.caption.copyWith(
                                  color: isUser
                                      ? colorScheme.onPrimary.withOpacity(0.85)
                                      : (isDark ? colorScheme.onSurface.withOpacity(0.7) : colorScheme.onSurfaceVariant.withOpacity(0.7)),
                                ),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!isUser && widget.message.text.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Semantics(
                    label: 'Play message audio',
                    button: true,
                    child: InkWell(
                      onTap: _playMessage,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          _isSpeaking ? Icons.stop_circle : Icons.play_circle,
                          color: Theme.of(context).colorScheme.primary,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ]
              ],
            ),
          ],
        ),
      ),
    );
  }
}
