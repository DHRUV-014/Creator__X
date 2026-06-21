import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../services/api_service.dart';
import '../services/google_auth_service.dart';
import 'wallet_connect_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;
  String? _error;
  String _backendStatus = 'Checking backend…';

  @override
  void initState() {
    super.initState();
    _pingBackend();
  }

  Future<void> _pingBackend() async {
    try {
      final msg = await ApiService.instance.health();
      if (mounted) setState(() => _backendStatus = '✓ Backend: $msg');
    } catch (e) {
      if (mounted) {
        setState(() => _backendStatus =
            '✗ Backend unreachable at ${AppConstants.baseUrl}');
      }
    }
  }

  Future<void> _googleLogin() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final idToken = await GoogleAuthService.instance.signInGetIdToken();
      if (idToken == null) {
        // User cancelled the Google sign-in sheet.
        if (mounted) setState(() => _busy = false);
        return;
      }
      await ApiService.instance.googleLogin(idToken);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const WalletConnectScreen()),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _devLogin() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.instance.devLogin();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const WalletConnectScreen()),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.bolt, size: 72, color: Color(0xFF6C5CE7)),
              const SizedBox(height: 12),
              const Text(
                'CreatorX',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Trade your favourite creators',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 48),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(_error!,
                      style: const TextStyle(color: Colors.redAccent)),
                ),
                const SizedBox(height: 16),
              ],
              FilledButton.icon(
                onPressed: _busy ? null : _googleLogin,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.account_circle),
                label: Text(_busy ? 'Signing in…' : 'Sign in with Google'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _busy ? null : _devLogin,
                icon: const Icon(Icons.bug_report_outlined, size: 18),
                label: const Text('Continue (Dev Login)'),
              ),
              const SizedBox(height: 14),
              Text(
                _backendStatus,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              const SizedBox(height: 4),
              const Text(
                'Sign in with your Google account, or use Dev Login\n'
                '(backend test bypass) for local testing.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white24, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
