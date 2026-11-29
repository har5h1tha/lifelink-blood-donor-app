import 'package:flutter/material.dart';
import '../models/chat_models.dart';
import '../models/user_model.dart';
import '../services/chat_service.dart';

class ChatViewModel extends ChangeNotifier {
  final ChatService _service = ChatService();

  String? errorMessage;

  // Screens listen to these streams with StreamBuilder.
  Stream<List<ChatModel>> myChats(String uid) => _service.streamMyChats(uid);
  Stream<List<MessageModel>> messages(String chatId) =>
      _service.streamMessages(chatId);

  /// Finds the chat with this user, or creates it. Returns null on failure.
  Future<ChatModel?> openChat({
    required UserModel me,
    required String otherUid,
  }) async {
    if (me.uid == otherUid) return null; // cannot chat with yourself
    try {
      return await _service.getOrCreateChat(me: me, otherUid: otherUid);
    } catch (_) {
      errorMessage = 'Could not open the chat. Please try again.';
      notifyListeners();
      return null;
    }
  }

  Future<bool> sendText({
    required String chatId,
    required String senderId,
    required String text,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return false;
    try {
      await _service.sendMessage(chatId: chatId, senderId: senderId, text: clean);
      return true;
    } catch (_) {
      errorMessage = 'Message not sent. Check your internet.';
      notifyListeners();
      return false;
    }
  }

  /// The user chose to share their number: send it as a 'contact' message.
  Future<bool> shareNumber({
    required String chatId,
    required UserModel me,
  }) async {
    try {
      await _service.sendMessage(
        chatId: chatId,
        senderId: me.uid,
        text: me.phone,
        type: msgContact,
      );
      return true;
    } catch (_) {
      errorMessage = 'Could not share your number. Please try again.';
      notifyListeners();
      return false;
    }
  }
}
