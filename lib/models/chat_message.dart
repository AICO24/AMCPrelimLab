class ChatMessage {
  final String text;
  final String role;
  final DateTime timestamp;
  final String? imageUrl;
  final String? imageData; // Base64 encoded image data
  final String? mimeType; // MIME type for image (e.g., 'image/jpeg')
  final String? audioUrl; // URL to audio if available
  final String? contentType; // 'text', 'image', 'audio', 'mixed'

  ChatMessage({
    required this.text,
    required this.role,
    required this.timestamp,
    this.imageUrl,
    this.imageData,
    this.mimeType,
    this.audioUrl,
    this.contentType,
  });

  bool get isUserMessage => role == "user";
  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;
  bool get hasImageData => imageData != null && imageData!.isNotEmpty;
  bool get hasAudio => audioUrl != null && audioUrl!.isNotEmpty;
  bool get isMultimodal => hasImage || hasAudio;
}
