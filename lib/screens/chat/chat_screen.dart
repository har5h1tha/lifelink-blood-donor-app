import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/colors.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_indicator.dart';
import '../../models/chat_models.dart';
import '../../models/user_model.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/chat_viewmodel.dart';

class ChatScreen extends StatefulWidget {
  final ChatModel chat;
  const ChatScreen({super.key, required this.chat});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _inputCtrl = TextEditingController();
  late final UserModel _me;
  late final Stream<List<MessageModel>> _stream;

  @override
  void initState() {
    super.initState();
    _me = context.read<AuthViewModel>().currentUser!;
    // Create the stream once, so rebuilds do not re-subscribe
    _stream = context.read<ChatViewModel>().messages(widget.chat.id);
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _inputCtrl.text;
    if (text.trim().isEmpty) return;
    _inputCtrl.clear();
    await context.read<ChatViewModel>().sendText(
          chatId: widget.chat.id,
          senderId: _me.uid,
          text: text,
        );
  }

  /// Asks for confirmation before sharing the phone number.
  Future<void> _confirmShare() async {
    final otherName = widget.chat.otherName(_me.uid);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Share your number?'),
        content: Text(
          '$otherName will be able to see and call your phone number. '
          'Share it only if you are comfortable.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Share'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<ChatViewModel>().shareNumber(chatId: widget.chat.id, me: _me);
    }
  }

  @override
  Widget build(BuildContext context) {
    final otherName = widget.chat.otherName(_me.uid);

    return Scaffold(
      appBar: AppBar(
        title: Text(otherName),
        actions: [
          IconButton(
            icon: const Icon(Icons.contact_phone_outlined),
            tooltip: 'Share my number',
            onPressed: _confirmShare,
          ),
        ],
      ),
      body: Column(
        children: [
          // Privacy reminder
          Container(
            width: double.infinity,
            color: AppColors.primaryLight,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.padding,
              vertical: AppSizes.gap,
            ),
            child: const Text(
              'Your phone number stays private until you choose to share it.',
              style: TextStyle(fontSize: 12, color: AppColors.primaryDark),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<MessageModel>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const EmptyState(
                    icon: Icons.error_outline,
                    message: 'Could not load messages.',
                  );
                }
                if (!snap.hasData) return const LoadingIndicator();
                // Newest first, because the list is built from the bottom
                final msgs = snap.data!.reversed.toList();
                if (msgs.isEmpty) {
                  return EmptyState(
                    icon: Icons.chat_bubble_outline,
                    message: 'Say hello to $otherName.',
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(AppSizes.padding),
                  itemCount: msgs.length,
                  itemBuilder: (context, i) => _MessageBubble(
                    msg: msgs[i],
                    isMine: msgs[i].senderId == _me.uid,
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.gap),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Type a message',
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: AppSizes.gap),
                  IconButton.filled(
                    icon: const Icon(Icons.send),
                    onPressed: _send,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final MessageModel msg;
  final bool isMine;
  const _MessageBubble({required this.msg, required this.isMine});

  Future<void> _call(String number) async {
    await launchUrl(Uri(scheme: 'tel', path: number));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = isMine ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = isMine ? scheme.onPrimary : scheme.onSurface;
    final time = DateFormat('hh:mm a').format(msg.createdAt);

    Widget content;
    if (msg.type == msgContact) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.phone_outlined, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                isMine ? 'You shared your number' : 'Phone number shared with you',
                style: TextStyle(color: fg, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            msg.text,
            style: TextStyle(color: fg, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          if (!isMine) ...[
            const SizedBox(height: AppSizes.gap),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.call),
              label: const Text('Call'),
              onPressed: () => _call(msg.text),
            ),
          ],
        ],
      );
    } else {
      content = Text(msg.text, style: TextStyle(color: fg));
    }

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppSizes.radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            content,
            const SizedBox(height: 2),
            Text(time, style: TextStyle(color: fg, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
