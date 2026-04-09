import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/chat_models.dart';

/// Firestore (protótipo):
/// `users/{uid}` — perfil
/// `users/{uid}/chats/{chatId}` — título e datas
/// `users/{uid}/chats/{chatId}/messages/{msgId}` — mensagens
class ChatFirestoreService {
  ChatFirestoreService._();

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>> userRef(String uid) =>
      _db.collection('users').doc(uid);

  static CollectionReference<Map<String, dynamic>> chatsCol(String uid) =>
      userRef(uid).collection('chats');

  /// Chamado no cadastro: cria o “espaço” do usuário.
  static Future<void> createUserProfile(User user) async {
    await userRef(user.uid).set({
      'email': user.email,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Login / abrir app: atualiza e-mail e último acesso (merge).
  static Future<void> syncUserProfile(User user) async {
    await userRef(user.uid).set(
      {
        'email': user.email,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Lista de chats (sem mensagens — use [loadMessages] ao abrir).
  static Stream<List<ChatSession>> chatSummariesStream(String uid) {
    return chatsCol(uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) {
      return snap.docs.map((doc) {
        final d = doc.data();
        final created = (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
        final title = (d['title'] as String?)?.trim().isNotEmpty == true
            ? d['title'] as String
            : 'Conversa';
        return ChatSession(
          id: doc.id,
          title: title,
          createdAt: created,
          messages: const [],
        );
      }).toList();
    });
  }

  static Future<List<Message>> loadMessages(String uid, String chatId) async {
    final col = chatsCol(uid).doc(chatId).collection('messages');
    final qs = await col.orderBy('createdAt', descending: false).get();
    return qs.docs.map((doc) {
      final m = doc.data();
      final sender = m['sender'] == 'user' ? Sender.user : Sender.assistant;
      final text = m['text'] as String? ?? '';
      final time = (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
      return Message(id: doc.id, sender: sender, text: text, time: time);
    }).toList();
  }

  /// Substitui mensagens no Firestore pelo estado atual do chat.
  static Future<void> persistFullChat(String uid, ChatSession session) async {
    if (session.messages.isEmpty) return;

    final chatRef = chatsCol(uid).doc(session.id);
    final msgCol = chatRef.collection('messages');

    final existing = await msgCol.get();
    const chunk = 450;
    for (var i = 0; i < existing.docs.length; i += chunk) {
      final batch = _db.batch();
      final end = i + chunk > existing.docs.length ? existing.docs.length : i + chunk;
      for (var j = i; j < end; j++) {
        batch.delete(existing.docs[j].reference);
      }
      await batch.commit();
    }

    for (var i = 0; i < session.messages.length; i += chunk) {
      final batch = _db.batch();
      final end = i + chunk > session.messages.length ? session.messages.length : i + chunk;
      for (var j = i; j < end; j++) {
        final m = session.messages[j];
        final ref = msgCol.doc(_messageDocId(m, j));
        batch.set(ref, {
          'sender': m.sender == Sender.user ? 'user' : 'assistant',
          'text': m.text,
          'createdAt': Timestamp.fromDate(m.time),
          'order': j,
        });
      }
      await batch.commit();
    }

    await chatRef.set(
      {
        'title': session.title,
        'createdAt': Timestamp.fromDate(session.createdAt),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  static String _messageDocId(Message m, int index) {
    final h = m.id.hashCode.abs();
    return 'm_${index}_${m.time.millisecondsSinceEpoch}_$h';
  }

  /// Remove o chat e todas as mensagens da subcoleção.
  static Future<void> deleteChat(String uid, String chatId) async {
    final chatRef = chatsCol(uid).doc(chatId);
    final msgCol = chatRef.collection('messages');
    final existing = await msgCol.get();
    const chunk = 450;
    for (var i = 0; i < existing.docs.length; i += chunk) {
      final batch = _db.batch();
      final end = i + chunk > existing.docs.length ? existing.docs.length : i + chunk;
      for (var j = i; j < end; j++) {
        batch.delete(existing.docs[j].reference);
      }
      await batch.commit();
    }
    await chatRef.delete();
  }
}
