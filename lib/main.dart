import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_config.dart';
import 'screens/auth_screen.dart';
import 'screens/chat_screen.dart';
import 'services/auth_service.dart';
import 'services/student_preferences.dart';

/// Initializes Firebase before displaying the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeFirebase();
  runApp(const StudentAssistantApp());
}

/// Root widget that switches between the account and chat screens.
class StudentAssistantApp extends StatefulWidget {
  const StudentAssistantApp({super.key, this.authService});

  final AuthService? authService;

  @override
  State<StudentAssistantApp> createState() => _StudentAssistantAppState();
}

class _StudentAssistantAppState extends State<StudentAssistantApp> {
  late final AuthService _authService =
      widget.authService ?? FirebaseAuthService();
  final _preferences = StudentPreferences();
  ThemeMode _themeMode = ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    try {
      final mode = await _preferences.loadThemeMode();
      if (mounted) setState(() => _themeMode = mode);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
    }
  }

  Future<void> _toggleThemeMode(BuildContext context) async {
    final mode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    setState(() => _themeMode = mode);
    try {
      await _preferences.saveThemeMode(mode);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Could not save the theme setting.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lightColors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6750A4),
      brightness: Brightness.light,
    );
    final darkColors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF8C7BFF),
      brightness: Brightness.dark,
    );

    return MaterialApp(
      title: 'AI Student Assistant',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: lightColors,
        scaffoldBackgroundColor: const Color(0xFFF7F5FC),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: lightColors.surfaceContainerHighest,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: darkColors,
        scaffoldBackgroundColor: const Color(0xFF10111B),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: darkColors.surfaceContainerHighest,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: StreamBuilder<User?>(
        stream: _authService.authStateChanges,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Scaffold(
              body: Center(child: Text('Could not check your sign-in status.')),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.data == null) {
            return AuthScreen(
              authService: _authService,
              isDarkTheme: _themeMode == ThemeMode.dark,
              onToggleTheme: () => _toggleThemeMode(context),
            );
          }
          return ChatScreen(
            userId: snapshot.data!.uid,
            isDarkTheme: _themeMode == ThemeMode.dark,
            onSignOut: () => _signOut(context),
            onToggleTheme: () => _toggleThemeMode(context),
          );
        },
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    try {
      await _authService.signOut();
    } on FirebaseAuthException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not sign out. Please try again.'),
          ),
        );
      }
    }
  }
}
