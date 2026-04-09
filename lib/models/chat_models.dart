enum Sender { user, assistant }

class Message {
  final String id;
  final Sender sender;
  final String text;
  final DateTime time;

  Message({
    required this.id,
    required this.sender,
    required this.text,
    DateTime? time,
  }) : time = time ?? DateTime.now();

  Message copyWith({String? text}) =>
      Message(id: id, sender: sender, text: text ?? this.text, time: time);
}

class ChatSession {
  final String id;
  final String title;
  final DateTime createdAt;
  final List<Message> messages;

  ChatSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.messages,
  });
}
