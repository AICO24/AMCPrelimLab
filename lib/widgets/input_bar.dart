import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../design_system.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

typedef SendMessageCallback = Future<void> Function(
  String text, {
  String? imageUrl,
  String? imageData,
  String? mimeType,
});

class InputBar extends StatefulWidget {
  final SendMessageCallback onSendMessage;
  final String chatId;

  const InputBar({super.key, required this.onSendMessage, required this.chatId});

  @override
  State<InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<InputBar> {
  final TextEditingController _textEditingController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final VoiceService _voiceService = VoiceService();
  bool _isListening = false;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _initializeVoice();
    // Update the UI when the text changes so the send button state
    // (enabled/disabled) rebuilds accordingly.
    _textEditingController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    // Trigger rebuild to refresh send button enabled state
    if (mounted) setState(() {});
  }

  Future<void> _initializeVoice() async {
    await _voiceService.initializeSpeechRecognition();
  }

  @override
  void dispose() {
    _textEditingController.removeListener(_onTextChanged);
    _textEditingController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    if (_isSending) return;
    final text = _textEditingController.text.trim();
    if (text.isEmpty) return;
    setState(() => _isSending = true);
    HapticFeedback.selectionClick();
    widget.onSendMessage(text).then((_) {
      _textEditingController.clear();
    }).catchError((e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Send failed: $e')));
    }).whenComplete(() => setState(() => _isSending = false));
  }

  Future<void> _pickAndSendImage() async {
    if (_isSending) return;
    try {
      final XFile? picked = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600);
      if (picked == null) return;

      final bytes = await picked.readAsBytes();

      final url = await StorageService.uploadChatImageBytes(bytes, widget.chatId);
      final base64Data = base64Encode(bytes);

      String mimeType = 'image/jpeg';
      if (picked.mimeType != null) {
        mimeType = picked.mimeType!;
      } else {
        final ext = picked.path.split('.').last.toLowerCase();
        switch (ext) {
          case 'png':
            mimeType = 'image/png';
            break;
          case 'gif':
            mimeType = 'image/gif';
            break;
          case 'webp':
            mimeType = 'image/webp';
            break;
        }
      }

      setState(() => _isSending = true);
      await widget.onSendMessage(
        '',
        imageUrl: url,
        imageData: base64Data,
        mimeType: mimeType,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Image send failed: $e')));
    } finally {
      setState(() => _isSending = false);
    }
  }

  Future<void> _handleVoiceInput() async {
    if (_isSending) return;
    try {
      if (!_isListening) {
        await _voiceService.startListening();
        setState(() => _isListening = true);
        HapticFeedback.selectionClick();
      } else {
        await _voiceService.stopListening();
        setState(() => _isListening = false);
        HapticFeedback.selectionClick();

        final recognizedText = _voiceService.recognizedText.trim();
        if (recognizedText.isNotEmpty) {
          _textEditingController.text = recognizedText;
          _sendMessage();
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Voice error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inputBgColor = isDark ? AppColors.darkSurface : const Color(0xFFF3F6FF);
    final inputTextColor = isDark ? Colors.white : AppColors.textPrimary;

    return Row(
      children: [
        Container(
          margin: const EdgeInsets.only(right: AppSpacing.small),
          child: IconButton(
            onPressed: _isSending ? null : _pickAndSendImage,
            icon: const Icon(Icons.image, color: AppColors.primary),
            tooltip: 'Attach image',
          ),
        ),
        Container(
          margin: const EdgeInsets.only(right: AppSpacing.small),
          child: IconButton(
            onPressed: _isSending ? null : _handleVoiceInput,
            icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? AppColors.error : AppColors.primary),
            tooltip: 'Voice input',
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: AppSpacing.small),
            decoration: BoxDecoration(
              color: inputBgColor,
              borderRadius: BorderRadius.circular(AppRadius.medium),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  spreadRadius: 1,
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TextField(
              controller: _textEditingController,
              style: AppTextStyles.body.copyWith(color: inputTextColor),
              decoration: InputDecoration(
                hintText: 'Type your message...',
                hintStyle: AppTextStyles.body.copyWith(color: isDark ? Colors.white38 : AppColors.muted),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              onSubmitted: (value) => _sendMessage(),
              maxLines: null,
            ),
          ),
        ),
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _isSending ? AppColors.muted.withOpacity(0.12) : AppColors.primary,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.22),
                spreadRadius: 2,
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: IconButton(
            onPressed: (_isSending || _textEditingController.text.trim().isEmpty) ? null : _sendMessage,
            icon: _isSending
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
                : const Icon(Icons.send, color: Colors.white, size: 20),
            padding: const EdgeInsets.all(8),
            tooltip: 'Send message',
          ),
        ),
      ],
    );
  }
}
 