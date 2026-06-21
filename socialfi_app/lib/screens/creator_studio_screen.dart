import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/wallet_service.dart';
import 'sentiment_screen.dart';

/// Creator Studio. Branches on whether the signed-in user is already a creator:
/// - not a creator  -> onboarding (YT channel → sentiment → mint token)
/// - is a creator   -> dashboard (earnings, transactions, withdraw)
class CreatorStudioScreen extends StatefulWidget {
  const CreatorStudioScreen({super.key});

  @override
  State<CreatorStudioScreen> createState() => _CreatorStudioScreenState();
}

class _CreatorStudioScreenState extends State<CreatorStudioScreen> {
  UserProfile? _me;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMe();
  }

  Future<void> _loadMe() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = await ApiService.instance.me();
      if (mounted) setState(() => _me = me);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isCreator =>
      _me?.isCreator == true && _me?.creatorProfile?.tokenContract != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Creator Studio')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                )
              : _isCreator
                  ? _CreatorDashboardView(me: _me!)
                  : _OnboardingView(me: _me!, onRegistered: _loadMe),
    );
  }
}

// ---------------------------------------------------------------------------
// Onboarding: submit YT channel → run sentiment → mint token & go live.
// ---------------------------------------------------------------------------
class _OnboardingView extends StatefulWidget {
  final UserProfile me;
  final Future<void> Function() onRegistered;
  const _OnboardingView({required this.me, required this.onRegistered});

  @override
  State<_OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<_OnboardingView> {
  final _controller =
      TextEditingController(text: 'UC_x5XG1OV2P6uZZ5FSM9Ttw');
  SentimentResult? _sentiment;
  bool _analyzing = false;
  bool _registering = false;
  bool? _modelLoaded;
  String? _error;

  bool get _walletReady =>
      WalletService.instance.isConnected &&
      (widget.me.walletAddress != null);

  @override
  void initState() {
    super.initState();
    ApiService.instance.sentimentModelLoaded().then((v) {
      if (mounted) setState(() => _modelLoaded = v);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    final id = _controller.text.trim();
    if (id.isEmpty) return;
    setState(() {
      _analyzing = true;
      _error = null;
      _sentiment = null;
    });
    try {
      final r = await ApiService.instance.analyzeSentiment(id);
      if (mounted) setState(() => _sentiment = r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _register() async {
    final id = _controller.text.trim();
    if (id.isEmpty) return;
    if (!_walletReady) {
      setState(() => _error =
          'Link a wallet first (connect MetaMask from the dashboard).');
      return;
    }
    setState(() {
      _registering = true;
      _error = null;
    });
    try {
      final res = await ApiService.instance.registerCreator(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Token live at ${_short(res.tokenContract)} ✓'),
      ));
      await widget.onRegistered();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Become a creator',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text(
          'Mint your own creator token. We pull your YouTube metrics to set the '
          'tier & price, then deploy your contract on Base Sepolia.',
          style: TextStyle(color: Colors.white54),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _controller,
          decoration: const InputDecoration(
            labelText: 'YouTube Channel ID',
            hintText: 'UCxxxxxxxxxxxxxxxxxxxxxx',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              _modelLoaded == true ? Icons.check_circle : Icons.hourglass_empty,
              size: 14,
              color: _modelLoaded == true ? Colors.green : Colors.white38,
            ),
            const SizedBox(width: 6),
            Text(
              _modelLoaded == null
                  ? 'Checking AI model…'
                  : _modelLoaded == true
                      ? 'AI sentiment model: loaded'
                      : 'AI sentiment model: unavailable',
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _analyzing ? null : _analyze,
          icon: _analyzing
              ? const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.psychology),
          label: Text(_analyzing ? 'Analyzing…' : 'Run sentiment analysis'),
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ),
        if (_sentiment != null) SentimentResultView(result: _sentiment!),
        const SizedBox(height: 24),
        if (!_walletReady)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'A linked wallet is required to mint your token.',
              style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
            ),
          ),
        FilledButton.icon(
          onPressed: _registering ? null : _register,
          icon: _registering
              ? const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.rocket_launch),
          label: Text(_registering
              ? 'Deploying contract on-chain…'
              : 'Create my token & go live'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: const Color(0xFF6C5CE7),
          ),
        ),
        if (_registering)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'This sends a real deploy transaction — it can take up to a minute.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Creator dashboard: token summary, earnings + withdraw, transaction history.
// ---------------------------------------------------------------------------
class _CreatorDashboardView extends StatefulWidget {
  final UserProfile me;
  const _CreatorDashboardView({required this.me});

  @override
  State<_CreatorDashboardView> createState() => _CreatorDashboardViewState();
}

class _CreatorDashboardViewState extends State<_CreatorDashboardView> {
  CreatorEarnings? _earnings;
  List<CreatorTxn> _txns = [];
  CreatorDetail? _detail;
  bool _loading = true;
  bool _withdrawing = false;
  String? _error;

  CreatorProfile get _cp => widget.me.creatorProfile!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.instance.creatorEarnings(),
        ApiService.instance.creatorTransactions(),
        ApiService.instance.creatorDetail(widget.me.userId),
      ]);
      if (mounted) {
        setState(() {
          _earnings = results[0] as CreatorEarnings;
          _txns = results[1] as List<CreatorTxn>;
          _detail = results[2] as CreatorDetail;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _withdraw() async {
    final contract = _cp.tokenContract;
    if (contract == null) return;
    if (!WalletService.instance.isConnected) {
      _snack('Connect your wallet to withdraw.', error: true);
      return;
    }
    setState(() => _withdrawing = true);
    try {
      _snack('Confirm the withdrawal in your wallet…');
      await WalletService.instance.creatorWithdraw(contract);
      _snack('Withdrawal submitted ✓');
      await _load();
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _withdrawing = false);
    }
  }

  void _snack(String m, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: error ? Colors.red[700] : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _tokenCard(),
          const SizedBox(height: 16),
          _earningsCard(),
          const SizedBox(height: 20),
          const Text('Recent activity',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          if (_txns.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No transactions yet',
                    style: TextStyle(color: Colors.white38)),
              ),
            ),
          ..._txns.map(_txnTile),
        ],
      ),
    );
  }

  Widget _tokenCard() {
    final price = _detail?.priceUsdc;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(widget.me.displayName ?? 'My token',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const Spacer(),
                Chip(label: Text('${_cp.tierName} tier')),
              ],
            ),
            const SizedBox(height: 8),
            _kv('Price', price != null
                ? '\$${price.toStringAsFixed(4)}'
                : '\$${_cp.basePriceUsdc.toStringAsFixed(4)} (base)'),
            _kv('Supply', _detail?.currentSupply.toString() ?? '—'),
            _kv('Subscribers', _cp.subscriberCount.toString()),
            if (_cp.tokenContract != null)
              _kv('Contract', _short(_cp.tokenContract!)),
          ],
        ),
      ),
    );
  }

  Widget _earningsCard() {
    final usdc = _earnings?.earningsUsdc ?? 0;
    final canWithdraw = usdc > 0 && !_withdrawing;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF6C5CE7).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF6C5CE7).withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Withdrawable earnings',
              style: TextStyle(color: Colors.white60, fontSize: 13)),
          const SizedBox(height: 6),
          Text('\$${usdc.toStringAsFixed(4)}',
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canWithdraw ? _withdraw : null,
              icon: _withdrawing
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.account_balance),
              label: Text(_withdrawing ? 'Withdrawing…' : 'Withdraw to my wallet'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _txnTile(CreatorTxn t) {
    final buy = t.eventType.toUpperCase() == 'BUY';
    return Card(
      child: ListTile(
        leading: Icon(buy ? Icons.arrow_downward : Icons.arrow_upward,
            color: buy ? Colors.green : Colors.red),
        title: Text('${t.eventType.toUpperCase()} • \$${t.priceUsdc.toStringAsFixed(4)}'),
        subtitle: Text('Supply ${t.supply}'
            '${t.txHash != null ? ' • ${_short(t.txHash!)}' : ''}'),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(color: Colors.white54)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

String _short(String s) => s.length <= 12
    ? s
    : '${s.substring(0, 6)}…${s.substring(s.length - 4)}';
