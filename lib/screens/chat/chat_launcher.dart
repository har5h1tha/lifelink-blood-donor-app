import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/chat_viewmodel.dart';
import 'chat_screen.dart';

/// Call this from any "Chat" button:
///   startChatWith(context, donor.uid);
Future<void> startChatWith(BuildContext context, String otherUid) async {
  final messenger = ScaffoldMessenger.of(context);

  if (useDummyData) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Chat works once Firebase is connected.')),
    );
    return;
  }

  final me = context.read<AuthViewModel>().currentUser;
  if (me == null) return;

  final chat = await context.read<ChatViewModel>().openChat(me: me, otherUid: otherUid);
  if (!context.mounted) return;

  if (chat == null) {
    messenger.showSnackBar(const SnackBar(content: Text('Could not open the chat.')));
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => ChatScreen(chat: chat)),
  );
}
