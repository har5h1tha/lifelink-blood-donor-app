import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants.dart';
import '../models/chat_models.dart';
import '../models/user_model.dart';

/// Firestore access for chats. No UI, no state.
/// Data layout:
///   chats/{chatId}                    -> ChatModel
///   chats/{chatId}/messages/{msgId}   -> MessageModel
class ChatService {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// One chat per pair of users: sort the two ids so A+B and B+A give the same id.
  String chatIdFor(String a, String b) {
    final ids = [a, b]..sort();
    return ids.join('_');
  }

  Future<ChatModel> getOrCreateChat({
    required UserModel me,
    required String otherUid,
  }) async {
    final id = chatIdFor(me.uid, otherUid);
    final ref = _db.collection('chats').doc(id);

    final doc = await ref.get();
    if (doc.exists) return ChatModel.fromMap(doc.data()!, doc.id);

    // New chat: look up the other person's name
    final otherDoc = await _db.collection(usersCollection).doc(otherUid).get();
    final otherName = (otherDoc.data()?['name'] as String?) ?? 'User';

    final chat = ChatModel(
      id: id,
      participants: [me.uid, otherUid],
      names: {me.uid: me.name, otherUid: otherName},
      lastMessage: '',
      lastMessageAt: DateTime.now(),
    );
    await ref.set(chat.toMap());
    return chat;
  }

  /// All chats of this user that have at least one message, newest first.
  /// (Sorted on the phone, so no Firestore index is needed.)
  Stream<List<ChatModel>> streamMyChats(String uid) {
    return _db
        .collection('chats')
        .where('participants', arrayContains: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => ChatModel.fromMap(d.data(), d.id))
          .where((c) => c.lastMessage.isNotEmpty)
          .toList();
      list.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
      return list;
    });
  }

  Stream<List<MessageModel>> streamMessages(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => MessageModel.fromMap(d.data(), d.id)).toList());
  }

  /// Saves the message and updates the chat's "last message" in one batch,
  /// so both succeed or both fail.
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
    String type = msgText,
  }) async {
    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();
    final now = DateTime.now();

    final batch = _db.batch();
    batch.set(
      msgRef,
      MessageModel(
        id: msgRef.id,
        senderId: senderId,
        text: text,
        type: type,
        createdAt: now,
      ).toMap(),
    );
    batch.update(chatRef, {
      // never show a phone number in the chat list preview
      'lastMessage': type == msgContact ? 'Shared a phone number' : text,
      'lastMessageAt': now.toIso8601String(),
    });
    await batch.commit();
  }
}
