import 'package:flutter/material.dart';
import 'package:reown_appkit/reown_appkit.dart';

import '../services/api_service.dart';
import '../services/wallet_service.dart';
import 'home_screen.dart';

/// Post-login gate: ensures a wallet is connected (and linked to the account)
/// before entering the dashboard. Auto-forwards if a session was restored.
class WalletConnectScreen extends StatefulWidget {
  const WalletConnectScreen({super.key});

  @override
  State<WalletConnectScreen> createState() => _WalletConnectScreenState();
}

class _WalletConnectScreenState extends State<WalletConnectScreen> {
  bool _ready = false;
  bool _busy = false;
  bool _forwarding = false;
  String? _error;
  void Function(ModalConnect)? _onConnect;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    if (_onConnect != null) {
      WalletService.instance.modal?.onModalConnect.unsubscribe(_onConnect!);
      WalletService.instance.modal?.onModalUpdate.unsubscribe(_onConnect!);
    }
    super.dispose();
  }

  Future<void> _init() async {
    try {
      await WalletService.instance.init();
      _onConnect = (_) => _proceed(link: true);
      WalletService.instance.modal!.onModalConnect.subscribe(_onConnect!);
      WalletService.instance.modal!.onModalUpdate.subscribe(_onConnect!);
      if (WalletService.instance.isConnected) {
        _proceed(link: true);
        return;
      }
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Wallet init failed: $e');
    }
  }

  Future<void> _connect() async {
    if (!_ready) return;
    setState(() => _busy = true);
    try {
      await WalletService.instance.connect();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // Fallback: if the connect event didn't drive navigation but we are in fact
    // connected after the modal closed, proceed to the dashboard anyway.
    if (WalletService.instance.isConnected) {
      await _proceed(link: true);
    }
  }

  /// Links the wallet to the backend account (if connected) and enters the app.
  Future<void> _proceed({required bool link}) async {
    if (_forwarding) return;
    _forwarding = true;
    if (link) {
      final addr = WalletService.instance.address;
      if (addr != null) {
        try {
          await ApiService.instance.linkWallet(addr);
        } catch (_) {}
      }
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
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
              const Icon(Icons.account_balance_wallet,
                  size: 64, color: Color(0xFF6C5CE7)),
              const SizedBox(height: 16),
              const Text('Connect your wallet',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                'Connect MetaMask on Base Sepolia to trade creator tokens '
                'and link your account.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54),
              ),
              const SizedBox(height: 36),
              if (_error != null) ...[
                Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent)),
                const SizedBox(height: 16),
              ],
              FilledButton.icon(
                onPressed: (!_ready || _busy) ? null : _connect,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.account_balance_wallet),
                label: Text(_ready ? 'Connect Wallet (MetaMask)' : 'Preparing…'),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16)),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy ? null : () => _proceed(link: false),
                child: const Text('Browse only (no wallet)'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
