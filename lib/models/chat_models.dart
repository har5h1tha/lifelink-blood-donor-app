// Message types
const String msgText = 'text';
const String msgContact = 'contact'; // a phone number the sender chose to share

class ChatModel {
  final String id; // both user ids, sorted and joined with '_'
  final List<String> participants; // exactly 2 user ids
  final Map<String, String> names; // uid -> display name
  final String lastMessage;
  final DateTime lastMessageAt;

  ChatModel({
    required this.id,
    required this.participants,
    required this.names,
    required this.lastMessage,
    required this.lastMessageAt,
  });

  String otherUid(String myUid) =>
      participants.firstWhere((u) => u != myUid, orElse: () => myUid);

  String otherName(String myUid) => names[otherUid(myUid)] ?? 'User';

  Map<String, dynamic> toMap() => {
        'participants': participants,
        'names': names,
        'lastMessage': lastMessage,
        'lastMessageAt': lastMessageAt.toIso8601String(),
      };

  factory ChatModel.fromMap(Map<String, dynamic> m, String id) => ChatModel(
        id: id,
        participants: List<String>.from(m['participants'] ?? []),
        names: Map<String, String>.from(m['names'] ?? {}),
        lastMessage: m['lastMessage'] ?? '',
        lastMessageAt: m['lastMessageAt'] != null
            ? DateTime.parse(m['lastMessageAt'])
            : DateTime.now(),
      );
}

class MessageModel {
  final String id;
  final String senderId;
  final String text; // for type 'contact' this is the shared phone number
  final String type; // msgText or msgContact
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.senderId,
    required this.text,
    required this.type,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'senderId': senderId,
        'text': text,
        'type': type,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MessageModel.fromMap(Map<String, dynamic> m, String id) => MessageModel(
        id: id,
        senderId: m['senderId'] ?? '',
        text: m['text'] ?? '',
        type: m['type'] ?? msgText,
        createdAt: m['createdAt'] != null
            ? DateTime.parse(m['createdAt'])
            : DateTime.now(),
      );
}
