import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/colors.dart';
import '../../core/constants.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_indicator.dart';
import '../../models/chat_models.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/chat_viewmodel.dart';
import 'chat_screen.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  String _time(DateTime t) {
    final now = DateTime.now();
    final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay ? DateFormat('hh:mm a').format(t) : DateFormat('dd MMM').format(t);
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthViewModel>().currentUser;

    Widget body;
    if (me == null) {
      body = const EmptyState(icon: Icons.person_off_outlined, message: 'Please log in');
    } else if (useDummyData) {
      body = const EmptyState(
        icon: Icons.cloud_off_outlined,
        message: 'Chat works once Firebase is connected.',
      );
    } else {
      body = StreamBuilder<List<ChatModel>>(
        stream: context.read<ChatViewModel>().myChats(me.uid),
        builder: (context, snap) {
          if (snap.hasError) {
            return const EmptyState(
              icon: Icons.error_outline,
              message: 'Could not load your messages.',
            );
          }
          if (!snap.hasData) return const LoadingIndicator();
          final chats = snap.data!;
          if (chats.isEmpty) {
            return const EmptyState(
              icon: Icons.chat_bubble_outline,
              message: 'No messages yet.\nOpen a donor or a request and tap Chat.',
            );
          }
          return ListView.separated(
            itemCount: chats.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final chat = chats[i];
              final name = chat.otherName(me.uid);
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primaryLight,
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(chat.lastMessage, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(
                  _time(chat.lastMessageAt),
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ChatScreen(chat: chat)),
                ),
              );
            },
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: body,
    );
  }
}
