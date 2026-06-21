import 'package:flutter/material.dart';

import 'package:reown_appkit/reown_appkit.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/google_auth_service.dart';
import '../services/wallet_service.dart';
import 'login_screen.dart';
import 'creator_detail_screen.dart';
import 'creator_studio_screen.dart';
import 'portfolio_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  UserProfile? _profile;
  // Bumped whenever the Portfolio tab is opened so it reloads and reflects the
  // latest holdings after buying/selling passes.
  int _portfolioKey = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final p = await ApiService.instance.me();
      if (mounted) setState(() => _profile = p);
    } catch (_) {}
  }

  Future<void> _logout() async {
    await ApiService.instance.logout();
    try {
      await GoogleAuthService.instance.signOut();
    } catch (_) {}
    try {
      await WalletService.instance.disconnect();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  /// Prefer the live connected wallet, then the backend-linked one.
  String get _wallet =>
      WalletService.instance.address ??
      _profile?.walletAddress ??
      AppConstants.mockWallet;

  Future<void> _openStudio() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CreatorStudioScreen()),
    );
    _loadProfile(); // refresh in case the user just became a creator
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['CreatorX Market', 'My Portfolio'];
    final bodies = [
      const _MarketTab(),
      PortfolioTab(key: ValueKey(_portfolioKey), wallet: _wallet),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index]),
        actions: [
          IconButton(
            onPressed: _openStudio,
            tooltip: 'Creator Studio',
            icon: const Icon(Icons.video_settings),
          ),
          IconButton(
            onPressed: _logout,
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: bodies),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          // Reopening Portfolio forces a fresh load (reflects latest trades).
          if (i == 1) _portfolioKey++;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.storefront), label: 'Market'),
          NavigationDestination(icon: Icon(Icons.pie_chart), label: 'Portfolio'),
        ],
      ),
    );
  }
}

/// The market tab: profile card, on-chain market banner, creators list.
class _MarketTab extends StatefulWidget {
  const _MarketTab();

  @override
  State<_MarketTab> createState() => _MarketTabState();
}

class _MarketTabState extends State<_MarketTab> {
  UserProfile? _profile;
  MarketStatus? _market;
  List<CreatorSummary> _creators = [];
  bool _loading = true;
  String? _error;

  bool _walletReady = false;
  bool _walletBusy = false;
  void Function(ModalConnect)? _onConnect;
  void Function(ModalDisconnect)? _onDisconnect;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initWallet());
  }

  @override
  void dispose() {
    final modal = WalletService.instance.modal;
    if (_onConnect != null) modal?.onModalConnect.unsubscribe(_onConnect!);
    if (_onConnect != null) modal?.onModalUpdate.unsubscribe(_onConnect!);
    if (_onDisconnect != null) modal?.onModalDisconnect.unsubscribe(_onDisconnect!);
    super.dispose();
  }

  Future<void> _initWallet() async {
    try {
      await WalletService.instance.init();
      _onConnect = (_) => _handleWalletConnected();
      _onDisconnect = (_) {
        if (mounted) setState(() {});
      };
      final modal = WalletService.instance.modal!;
      modal.onModalConnect.subscribe(_onConnect!);
      modal.onModalUpdate.subscribe(_onConnect!);
      modal.onModalDisconnect.subscribe(_onDisconnect!);
      // If a session was restored from storage, link it now.
      if (WalletService.instance.isConnected) _handleWalletConnected();
      if (mounted) setState(() => _walletReady = true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Wallet init failed: $e');
    }
  }

  /// Links the connected wallet address to the backend account.
  Future<void> _handleWalletConnected() async {
    final addr = WalletService.instance.address;
    if (addr == null) return;
    try {
      await ApiService.instance.linkWallet(addr);
    } catch (_) {}
    await _load();
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Wallet linked: ${_short(addr)}')),
      );
    }
  }

  Future<void> _connectWallet() async {
    if (!_walletReady) return;
    setState(() => _walletBusy = true);
    try {
      await WalletService.instance.connect();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red[700]),
        );
      }
    } finally {
      if (mounted) setState(() => _walletBusy = false);
    }
  }

  Future<void> _disconnectWallet() async {
    try {
      await WalletService.instance.disconnect();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.instance.me(),
        ApiService.instance.marketStatus(),
        ApiService.instance.creators(),
      ]);
      setState(() {
        _profile = results[0] as UserProfile;
        _market = results[1] as MarketStatus;
        _creators = results[2] as List<CreatorSummary>;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _profileCard(),
                const SizedBox(height: 12),
                _marketBanner(),
                const SizedBox(height: 20),
                const Text('Creators',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (_error != null) _errorBox(_error!),
                if (_creators.isEmpty && _error == null) _emptyCreators(),
                ..._creators.map(_creatorTile),
              ],
            ),
    );
  }

  Widget _profileCard() {
    final p = _profile;
    final connectedAddr = WalletService.instance.address;
    final isConnected = WalletService.instance.isConnected && connectedAddr != null;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(p?.displayName ?? 'User #${p?.userId ?? '?'}'),
            subtitle: Text(
              isConnected
                  ? 'Wallet: ${_short(connectedAddr)}'
                  : 'No wallet connected',
            ),
            trailing:
                Chip(label: Text(p?.isCreator == true ? 'Creator' : 'Investor')),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: isConnected
                  ? OutlinedButton.icon(
                      onPressed: _disconnectWallet,
                      icon: const Icon(Icons.link_off, size: 18),
                      label: const Text('Disconnect wallet'),
                    )
                  : FilledButton.icon(
                      onPressed:
                          (!_walletReady || _walletBusy) ? null : _connectWallet,
                      icon: _walletBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.account_balance_wallet, size: 18),
                      label: Text(_walletReady
                          ? 'Connect Wallet (MetaMask)'
                          : 'Preparing wallet…'),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _marketBanner() {
    final open = _market?.isOpen ?? false;
    final c = open ? Colors.green : Colors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(open ? Icons.lock_open : Icons.lock, color: c),
          const SizedBox(width: 12),
          Text(open ? 'Market is OPEN' : 'Market is CLOSED',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const Spacer(),
          const Text('on-chain', style: TextStyle(color: Colors.white38)),
        ],
      ),
    );
  }

  Widget _creatorTile(CreatorSummary c) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text(c.name.isNotEmpty ? c.name[0] : '?')),
        title: Text(c.name),
        subtitle: Text(
            '${AppConstants.tierNames[c.tier] ?? 'Tier ${c.tier}'} • AI x${c.aiModifier.toStringAsFixed(2)}'),
        trailing: Text('\$${c.priceUsdc.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CreatorDetailScreen(
              creatorId: c.id,
              // Same wallet key the Portfolio tab queries, so trades show up there.
              wallet: WalletService.instance.address ??
                  _profile?.walletAddress ??
                  AppConstants.mockWallet,
            ),
          ),
        ).then((_) => _load()),
      ),
    );
  }

  Widget _emptyCreators() => Container(
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: const Column(
          children: [
            Icon(Icons.people_outline, size: 48, color: Colors.white24),
            SizedBox(height: 12),
            Text('No creators registered yet',
                style: TextStyle(color: Colors.white54)),
          ],
        ),
      );

  Widget _errorBox(String msg) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(msg, style: const TextStyle(color: Colors.redAccent)),
      );

  String _short(String addr) => addr.length <= 12
      ? addr
      : '${addr.substring(0, 6)}…${addr.substring(addr.length - 4)}';
}
