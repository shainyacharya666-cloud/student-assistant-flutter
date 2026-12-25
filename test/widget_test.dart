// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/screens/auth_screen.dart';
import 'package:flutter_application_1/screens/chat_screen.dart';
import 'package:flutter_application_1/models/chat_conversation.dart';
import 'package:flutter_application_1/models/chat_message.dart';
import 'package:flutter_application_1/services/ai_service.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_application_1/services/chat_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App renders successfully', (WidgetTester tester) async {
    await tester.pumpWidget(
      StudentAssistantApp(authService: _FakeAuthService()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Registration validates fields and creates an account', (
    WidgetTester tester,
  ) async {
    final authService = _FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(home: AuthScreen(authService: authService)),
    );

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();
    expect(find.text('Enter your email.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'student@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secure123');
    await tester.enterText(find.byType(TextFormField).at(2), 'secure123');
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();

    expect(authService.createdEmail, 'student@example.com');
    expect(authService.createdPassword, 'secure123');
  });

  testWidgets('Displays Firebase authentication errors', (
    WidgetTester tester,
  ) async {
    final authService = _FakeAuthService()
      ..signInError = FirebaseAuthException(code: 'invalid-credential');
    await tester.pumpWidget(
      MaterialApp(home: AuthScreen(authService: authService)),
    );

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'student@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secure123');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
  });

  testWidgets('Suggested question streams one answer with selected settings', (
    WidgetTester tester,
  ) async {
    final aiService = _FakeAiChatService();
    final repository = _FakeChatRepository();
    await _pumpChat(tester, aiService, repository);

    const question = 'Explain photosynthesis in simple terms';
    await tester.tap(find.text(question));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await _pumpRequest(tester);

    expect(aiService.requestCount, 1);
    expect(find.text(question), findsOneWidget);
    expect(find.text('A helpful answer.'), findsOneWidget);
    expect(find.text('Assistant is responding...'), findsNothing);
    expect(find.text('Assistant is thinking...'), findsNothing);
    expect(aiService.lastSubject, 'General');
    expect(aiService.lastStudyMode, 'Explain');
    expect(
      repository.savedMessages.where((message) => message.isUser),
      hasLength(1),
    );
  });

  testWidgets('Retry reuses the question without adding a duplicate bubble', (
    WidgetTester tester,
  ) async {
    final aiService = _FakeAiChatService()..failFirstRequest = true;
    final repository = _FakeChatRepository();
    await _pumpChat(tester, aiService, repository);

    await tester.enterText(find.byType(TextField), 'Why is the sky blue?');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await _pumpRequest(tester);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await _pumpRequest(tester);

    expect(find.text('Why is the sky blue?'), findsOneWidget);
    expect(find.text('A helpful answer.'), findsOneWidget);
    expect(aiService.requestCount, 2);
    expect(
      repository.savedMessages.where((message) => message.isUser),
      hasLength(1),
    );
  });

  testWidgets('Editing a failed question updates its bubble in place', (
    WidgetTester tester,
  ) async {
    final aiService = _FakeAiChatService()..failFirstRequest = true;
    final repository = _FakeChatRepository();
    await _pumpChat(tester, aiService, repository);

    await tester.enterText(find.byType(TextField), 'Old question');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await _pumpRequest(tester);
    await tester.tap(find.text('Edit question'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Updated question');
    await tester.tap(find.text('Send'));
    await _pumpRequest(tester);

    expect(find.text('Old question'), findsNothing);
    expect(find.text('Updated question'), findsOneWidget);
    expect(find.text('A helpful answer.'), findsOneWidget);
    expect(
      repository.savedMessages.where((message) => message.isUser).single.text,
      'Updated question',
    );
  });
}

Future<void> _pumpChat(
  WidgetTester tester,
  AiChatService aiService,
  ChatRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ChatScreen(
        userId: 'student-1',
        onSignOut: () async {},
        onToggleTheme: () {},
        isDarkTheme: true,
        aiService: aiService,
        chatRepository: repository,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpRequest(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

class _FakeAiChatService implements AiChatService {
  bool failFirstRequest = false;
  int requestCount = 0;
  String? lastSubject;
  String? lastStudyMode;

  @override
  Stream<String> streamResponse({
    required String question,
    required String subject,
    required String studyMode,
    required List<Map<String, String>> context,
  }) async* {
    requestCount += 1;
    lastSubject = subject;
    lastStudyMode = studyMode;
    if (failFirstRequest && requestCount == 1) {
      throw const AiException('Temporary error.');
    }
    yield 'A helpful ';
    yield 'answer.';
  }
}

class _FakeChatRepository implements ChatRepository {
  final Map<String, List<ChatMessage>> _messages = {};
  final List<ChatMessage> savedMessages = [];
  final List<ChatConversation> _conversations = [];
  int _nextConversationId = 0;

  @override
  Future<List<ChatConversation>> listConversations(String userId) async =>
      List.of(_conversations);

  @override
  Future<List<ChatMessage>> loadMessages(
    String userId,
    String conversationId,
  ) async => List.of(_messages[conversationId] ?? []);

  @override
  Future<String> createConversation(String userId, String title) async {
    final id = 'conversation-${_nextConversationId++}';
    _conversations.add(
      ChatConversation(id: id, title: title, updatedAt: DateTime.now()),
    );
    _messages[id] = [];
    return id;
  }

  @override
  Future<void> saveMessage(
    String userId,
    String conversationId,
    ChatMessage message,
  ) async {
    final messages = _messages[conversationId]!;
    final index = messages.indexWhere((item) => item.id == message.id);
    if (index == -1) {
      messages.add(message);
    } else {
      messages[index] = message;
    }
    savedMessages
      ..removeWhere((item) => item.id == message.id)
      ..add(message);
  }

  @override
  Future<void> clearMessages(String userId, String conversationId) async {
    _messages[conversationId]?.clear();
  }
}

class _FakeAuthService implements AuthService {
  String? createdEmail;
  String? createdPassword;
  FirebaseAuthException? signInError;

  @override
  Stream<User?> get authStateChanges => Stream<User?>.value(null);

  @override
  Future<void> createAccount(String email, String password) async {
    createdEmail = email;
    createdPassword = password;
  }

  @override
  Future<void> signIn(String email, String password) async {
    if (signInError case final error?) throw error;
  }

  @override
  Future<void> signOut() async {}
}
