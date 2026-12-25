import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/chat_conversation.dart';
import '../models/chat_message.dart';

abstract interface class ChatRepository {
  Future<List<ChatConversation>> listConversations(String userId);

  Future<List<ChatMessage>> loadMessages(String userId, String conversationId);

  Future<String> createConversation(String userId, String title);

  Future<void> saveMessage(
    String userId,
    String conversationId,
    ChatMessage message,
  );

  Future<void> clearMessages(String userId, String conversationId);
}

class FirestoreChatRepository implements ChatRepository {
  FirestoreChatRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _conversations(String userId) =>
      _firestore.collection('users').doc(userId).collection('chats');

  CollectionReference<Map<String, dynamic>> _messages(
    String userId,
    String conversationId,
  ) => _conversations(userId).doc(conversationId).collection('messages');

  @override
  Future<List<ChatConversation>> listConversations(String userId) async {
    final snapshot = await _conversations(userId)
        .orderBy('updatedAt', descending: true)
        .get();
    return snapshot.docs
        .map(
          (document) => ChatConversation(
            id: document.id,
            title: document.data()['title'] as String? ?? 'Study conversation',
            updatedAt: _dateTime(document.data()['updatedAt']),
          ),
        )
        .toList();
  }

  @override
  Future<List<ChatMessage>> loadMessages(
    String userId,
    String conversationId,
  ) async {
    final snapshot = await _messages(
      userId,
      conversationId,
    ).orderBy('timestamp').get();
    return snapshot.docs.map((document) {
      final data = document.data();
      return ChatMessage(
        id: document.id,
        text: data['text'] as String? ?? '',
        isUser: data['isUser'] as bool? ?? false,
        timestamp: _dateTime(data['timestamp']),
        errorMessage: data['errorMessage'] as String?,
        replyToId: data['replyToId'] as String?,
      );
    }).toList();
  }

  @override
  Future<String> createConversation(String userId, String title) async {
    final now = DateTime.now();
    final document = await _conversations(userId)
        .add({'title': title, 'createdAt': now, 'updatedAt': now});
    return document.id;
  }

  @override
  Future<void> saveMessage(
    String userId,
    String conversationId,
    ChatMessage message,
  ) async {
    final batch = _firestore.batch();
    batch.set(_messages(userId, conversationId).doc(message.id), {
      'text': message.text,
      'isUser': message.isUser,
      'timestamp': message.timestamp,
      'errorMessage': message.errorMessage,
      'replyToId': message.replyToId,
    });
    batch.update(_conversations(userId).doc(conversationId), {
      'updatedAt': DateTime.now(),
    });
    await batch.commit();
  }

  @override
  Future<void> clearMessages(String userId, String conversationId) async {
    final collection = _messages(userId, conversationId);
    while (true) {
      final snapshot = await collection.limit(400).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final document in snapshot.docs) {
        batch.delete(document.reference);
      }
      await batch.commit();
    }
  }

  DateTime _dateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    throw StateError('Chat history contains an invalid timestamp.');
  }
}
