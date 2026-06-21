import 'dart:async';
import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/ws_service.dart';

class CreatorDetailScreen extends StatefulWidget {
  final int creatorId;
  final String wallet;
  const CreatorDetailScreen({
    super.key,
    required this.creatorId,
    required this.wallet,
  });

  @override
  State<CreatorDetailScreen> createState() => _CreatorDetailScreenState();
}

class _CreatorDetailScreenState extends State<CreatorDetailScreen> {
  CreatorDetail? _detail;
  List<Candle> _candles = [];
  CreatorSentiment? _sentiment;
  bool _loading = true;
  String? _error;
  bool _trading = false;
  double? _livePrice;
  int _amount = 1;
  TradeQuote? _buyQuote;
  TradeQuote? _sellQuote;

  final _socket = MarketSocket();
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _socket.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.instance.creatorDetail(widget.creatorId),
        ApiService.instance.candles(widget.creatorId),
      ]);
      setState(() {
        _detail = results[0] as CreatorDetail;
        _candles = results[1] as List<Candle>;
        _loading = false;
      });
      _loadQuotes();
      _loadSentiment();
      _listenLive();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadQuotes() async {
    try {
      final b = await ApiService.instance.quote(creatorId: widget.creatorId, buy: true, amount: _amount);
      final s = await ApiService.instance
          .quote(creatorId: widget.creatorId, buy: false, amount: _amount)
          .catchError((_) => TradeQuote(isBuy: false, totalMicroUsdc: 0, feeMicroUsdc: 0));
      if (mounted) {
        setState(() {
          _buyQuote = b;
          _sellQuote = s.totalMicroUsdc > 0 ? s : null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _buyQuote = null);
    }
  }

  Future<void> _loadSentiment() async {
    try {
      final s = await ApiService.instance.creatorSentiment(widget.creatorId);
      if (mounted) setState(() => _sentiment = s);
    } catch (_) {}
  }

  void _setAmount(int v) {
    if (v < 1) v = 1;
    setState(() => _amount = v);
    _loadQuotes();
  }

  void _listenLive() {
    _sub?.cancel();
    try {
      _sub = _socket.connect(widget.creatorId).listen((msg) {
        if (msg['type'] == 'tick' && msg['data'] is Map) {
          final price = (msg['data']['price'] as num?)?.toDouble();
          if (price != null && mounted) setState(() => _livePrice = price);
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red[700] : null,
    ));
  }

  /// Mock trade: simulated buy/sell via the backend (no wallet signature).
  Future<void> _trade(bool buy) async {
    setState(() => _trading = true);
    try {
      await ApiService.instance.mockTrade(
        buy: buy,
        creatorId: widget.creatorId,
        wallet: widget.wallet,
        amount: _amount,
      );
      _snack('${buy ? 'Bought' : 'Sold'} $_amount pass(es)');
      _load();
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _trading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return Scaffold(
      appBar: AppBar(title: Text(d?.name ?? 'Creator')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent)),
                ))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _priceHeader(d!),
                    if (_sentiment != null) ...[
                      const SizedBox(height: 12),
                      _sentimentBadge(_sentiment!),
                    ],
                    const SizedBox(height: 20),
                    Text(
                        _usingSampleCandles
                            ? 'Price history (sample data)'
                            : 'Price history (5m)',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SizedBox(height: 220, child: _chart()),
                    const SizedBox(height: 24),
                    _stat('Tier',
                        AppConstants.tierNames[d.tier] ?? 'Tier ${d.tier}'),
                    _stat('Subscribers', d.subscribers.toString()),
                    _stat('Current supply', d.currentSupply.toString()),
                    _stat('AI modifier',
                        '${(d.aiModifierBps / 100).toStringAsFixed(1)}%'),
                    if (d.contractAddress != null)
                      _stat('Contract', _short(d.contractAddress!)),
                    const SizedBox(height: 24),
                    _amountSelector(),
                    const SizedBox(height: 12),
                    if (_buyQuote != null) _quoteRow(),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _trading ? null : () => _trade(true),
                            icon: _trading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.add),
                            label: const Text('Buy'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.green[600],
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _trading ? null : () => _trade(false),
                            icon: const Icon(Icons.remove),
                            label: const Text('Sell'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red[600],
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Trade creator passes instantly on Base Sepolia.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white30, fontSize: 11),
                    ),
                  ],
                ),
    );
  }

  Widget _priceHeader(CreatorDetail d) {
    final price = _livePrice ?? d.priceUsdc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(d.name,
            style:
                const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('\$${price.toStringAsFixed(4)}',
                style: const TextStyle(
                    fontSize: 30, fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            if (_livePrice != null)
              const Text('● live',
                  style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
          ],
        ),
      ],
    );
  }

  Widget _sentimentBadge(CreatorSentiment s) {
    final up = s.modifierBps >= 10000;
    final color = s.modifierBps == 10000
        ? Colors.orange
        : (up ? Colors.green : Colors.red);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.psychology, color: color, size: 20),
          const SizedBox(width: 10),
          Text('AI sentiment ${s.modifier.toStringAsFixed(2)}×',
              style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          const Spacer(),
          Text('${s.commentSample} comments',
              style: const TextStyle(color: Colors.white38, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _amountSelector() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Amount', style: TextStyle(fontWeight: FontWeight.w600)),
        Row(
          children: [
            IconButton.filledTonal(
              onPressed: _amount > 1 ? () => _setAmount(_amount - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('$_amount',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            ),
            IconButton.filledTonal(
              onPressed: () => _setAmount(_amount + 1),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }

  Widget _quoteRow() {
    final b = _buyQuote!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _quoteLine('Buy cost', b.totalUsdc, b.feeUsdc),
          if (_sellQuote != null) ...[
            const Divider(height: 18),
            _quoteLine('Sell return', _sellQuote!.totalUsdc, _sellQuote!.feeUsdc),
          ],
        ],
      ),
    );
  }

  Widget _quoteLine(String label, double total, double fee) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60)),
          Text('\$${total.toStringAsFixed(4)}  (fee \$${fee.toStringAsFixed(4)})',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      );

  /// True when the backend has too little real history to draw a chart, so we
  /// synthesize a plausible OHLC series for display.
  bool get _usingSampleCandles => _candles.length < 5;

  List<CandlestickSpot> _candleSpots() {
    if (!_usingSampleCandles) {
      return [
        for (var i = 0; i < _candles.length; i++)
          CandlestickSpot(
            x: i.toDouble(),
            open: _candles[i].open,
            high: _candles[i].high,
            low: _candles[i].low,
            close: _candles[i].close,
          ),
      ];
    }
    // Synthesize ~30 candles trending toward the current price (deterministic
    // per creator so it doesn't jump around on rebuilds).
    final target = (_livePrice ?? _detail?.priceUsdc ?? 1).toDouble();
    final rnd = Random(widget.creatorId * 7 + 13);
    final spots = <CandlestickSpot>[];
    var prevClose = target * 0.8;
    for (var i = 0; i < 30; i++) {
      final open = prevClose;
      final pull = (target - open) * 0.08; // gentle drift toward target
      final noise = (rnd.nextDouble() - 0.5) * target * 0.06;
      final close = (open + pull + noise).clamp(target * 0.3, target * 1.8);
      final high = max(open, close) + rnd.nextDouble() * target * 0.025;
      final low = max(0.0, min(open, close) - rnd.nextDouble() * target * 0.025);
      spots.add(CandlestickSpot(
          x: i.toDouble(), open: open, high: high, low: low, close: close));
      prevClose = close;
    }
    return spots;
  }

  Widget _chart() {
    final spots = _candleSpots();
    if (spots.isEmpty) {
      return const Center(
        child: Text('No price history yet',
            style: TextStyle(color: Colors.white38)),
      );
    }
    return CandlestickChart(
      CandlestickChartData(
        candlestickSpots: spots,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
      ),
    );
  }

  Widget _stat(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.white54)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  String _short(String addr) =>
      addr.length <= 12 ? addr : '${addr.substring(0, 6)}…${addr.substring(addr.length - 4)}';
}
