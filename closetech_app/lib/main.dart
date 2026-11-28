import 'dart:io' show Platform;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';
import 'providers/app_state.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell.dart';
import 'screens/profile_form_screen.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isAndroid) {
    try {
      await Firebase.initializeApp();
      AuthService.firebaseReady = true;
    } catch (_) {
      AuthService.firebaseReady = false;
    }
  }
  final app = AppState();
  await app.init();
  runApp(ChangeNotifierProvider.value(value: app, child: const ClosetechApp()));
}

class ClosetechApp extends StatelessWidget {
  const ClosetechApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Closetech',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _Root(),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (app.user == null) return const AuthScreen();
    if (!app.hasProfile) return const ProfileFormScreen();
    return const MainShell();
  }
}
