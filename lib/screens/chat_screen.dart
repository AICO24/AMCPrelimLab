import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../design_system.dart';
import '../models/chat_message.dart';
import '../models/expert.dart';
import '../widgets/message_bubble.dart';
import '../widgets/input_bar.dart';
import '../widgets/chat_history_drawer.dart';
import '../services/gemini_service.dart';
import '../services/firestore_service.dart';

class ChatScreen extends StatefulWidget {
  final Expert expert;
  final String? systemPrompt;
  final String? personaId; // optional: present when opened from a Persona

  const ChatScreen({super.key, required this.expert, this.systemPrompt, this.personaId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<ChatMessage> messages = [];
  final ScrollController scrollController = ScrollController();
  bool _isLoading = false;
  late final String _personaIdForSave;

  @override
  void initState() {
    super.initState();
    _saveLastExpert();
    // Add initial welcome message
    final welcome = ChatMessage(
      text: 'Hello! I\'m your ${widget.expert.name} assistant. How can I help you today?',
      role: 'model',
      timestamp: DateTime.now(),
    );

    messages.add(welcome);

    // Compute a persona id to use when saving messages. For user-created personas
    // this will be the persona's id; for built-in experts we create a stable
    // identifier so their conversations are also saved.
    _personaIdForSave = widget.personaId ?? 'builtin:${widget.expert.name}';

    // Persist the initial welcome message to Firestore (for both built-ins and user personas)
    Future.microtask(() async {
      final ok = await FirestoreService.savePersonaMessage(
        personaId: _personaIdForSave,
        personaName: widget.expert.name,
        messageData: {
          'text': welcome.text,
          'role': welcome.role,
          'timestamp': welcome.timestamp.toIso8601String(),
          'contentType': welcome.contentType ?? 'text',
        },
      );
      if (!ok) {
        // ignore: avoid_print
        print('Failed to save initial persona welcome message to Firestore');
      }
    });
  }

  Future<void> _saveLastExpert() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_expert', widget.expert.name);
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  void addMessage(
    String text,
    String role, {
    String? imageUrl,
    String? imageData,
    String? mimeType,
  }) {
    setState(() {
      messages.add(
        ChatMessage(
          text: text,
          role: role, // "user" or "model"
          timestamp: DateTime.now(),
          imageUrl: imageUrl,
          imageData: imageData,
          mimeType: mimeType,
        ),
      );
    });
    scrollToBottom();

    // Persist to Firestore when this chat belongs to a Persona
    if (_personaIdForSave.isNotEmpty) {
      final msg = messages.last;
      FirestoreService.savePersonaMessage(
        personaId: _personaIdForSave,
        personaName: widget.expert.name,
        messageData: {
          'text': msg.text,
          'role': msg.role,
          'timestamp': msg.timestamp.toIso8601String(),
          'imageUrl': msg.imageUrl ?? '',
          'mimeType': msg.mimeType ?? '',
          'audioUrl': msg.audioUrl ?? '',
          'contentType': msg.contentType ?? (msg.hasImage ? 'image' : 'text'),
        },
      ).then((ok) {
        if (!ok) {
          // ignore: avoid_print
          print('Failed to save persona message to Firestore');
        }
      }).catchError((e, st) {
        // ignore: avoid_print
        print('Error saving persona message: $e');
        // ignore: avoid_print
        print(st);
      });
    }
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // 🔥 MULTI-TURN HANDLER
  Future<void> handleSend(
    String text, {
    String? imageUrl,
    String? imageData,
    String? mimeType,
  }) async {
    // Add user message (text or image)
    addMessage(
      text,
      "user",
      imageUrl: imageUrl,
      imageData: imageData,
      mimeType: mimeType,
    );

    setState(() => _isLoading = true);

    try {
      // 🔥 SEND ENTIRE HISTORY TO GEMINI
      final aiResponse = await GeminiService.sendMultiTurnMessage(
        messages, // ← Entire conversation!
        widget.expert,
        systemPrompt: widget.systemPrompt,
      );

      // Add AI response
      addMessage(aiResponse, "model"); // ← role: "model"

      // Save chat history
      await saveChatHistory(widget.expert.name, aiResponse);
    } catch (e) {
      final errorMessage = '❌ Error: $e';
      addMessage(errorMessage, "model");

      // Save error message to chat history
      await saveChatHistory(widget.expert.name, errorMessage);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => Navigator.pop(context)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              child: Icon(
                widget.expert.icon,
                color: AppColors.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Text(widget.expert.name, style: AppTextStyles.h3),
          ],
        ),
        actions: [
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
              tooltip: 'Open history',
            ),
          ),
          IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              setState(() {
                messages.clear();
              });
            },
            tooltip: 'Clear Chat',
          ),
        ],
      ),
      drawer: const ChatHistoryDrawer(),
      body: SafeArea(
        child: Column(
          children: [
            // Messages
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6366F1).withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.expert.icon,
                              size: 48,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Start chatting with ${widget.expert.name}',
                            style: AppTextStyles.h3.copyWith(fontSize: 18),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Ask anything and get expert help!',
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        return ChatBubble(message: msg);
                      },
                    ),
            ),

            // Loading
            if (_isLoading)
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      padding: const EdgeInsets.all(4),
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Thinking...',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),

            // Input
            Container(
              padding: const EdgeInsets.all(AppSpacing.regular),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    spreadRadius: 1,
                    blurRadius: 6,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: InputBar(onSendMessage: handleSend, chatId: widget.expert.name),
            ),
          ],
        ),
      ),
    );
  }
}
