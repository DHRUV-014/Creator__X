import 'package:flutter/material.dart';

import 'core/app_keys.dart';
import 'services/api_service.dart';
import 'screens/login_screen.dart';
import 'screens/wallet_connect_screen.dart';

void main() {
  runApp(const SocialFiApp());
}

class SocialFiApp extends StatelessWidget {
  const SocialFiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CreatorX',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C5CE7),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0E0E14),
      ),
      home: const _AuthGate(),
    );
  }
}

/// Root of the navigation flow: stored token? -> wallet gate -> dashboard,
/// otherwise -> login. Keeps auth/wallet routing decisions in one place so the
/// rest of the app can assume the user is authenticated.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late Future<bool> _loggedIn;

  @override
  void initState() {
    super.initState();
    _loggedIn = ApiService.instance.isLoggedIn;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _loggedIn,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // Logged in → wallet gate (auto-forwards to dashboard if already
        // connected); otherwise → login.
        return (snap.data == true)
            ? const WalletConnectScreen()
            : const LoginScreen();
      },
    );
  }
}
