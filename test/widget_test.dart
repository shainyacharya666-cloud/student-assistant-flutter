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
import 'package:flutter_application_1/services/auth_service.dart';

void main() {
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
