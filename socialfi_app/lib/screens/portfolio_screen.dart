import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';

/// Shows the holdings for a wallet (GET /portfolio/{wallet}).
class PortfolioTab extends StatefulWidget {
  final String wallet;
  const PortfolioTab({super.key, required this.wallet});

  @override
  State<PortfolioTab> createState() => _PortfolioTabState();
}

class _PortfolioTabState extends State<PortfolioTab> {
  List<Holding> _holdings = [];
  bool _loading = true;
  String? _error;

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
      final h = await ApiService.instance.portfolio(widget.wallet);
      setState(() {
        _holdings = h;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  double get _total => _holdings.fold(0.0, (s, h) => s + h.totalValueUsdc);

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: const Color(0xFF6C5CE7).withValues(alpha: 0.2),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Portfolio Value',
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 6),
                  Text('\$${_total.toStringAsFixed(2)}',
                      style: const TextStyle(
                          fontSize: 32, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          if (_holdings.isEmpty && _error == null)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(
                child: Text('No holdings yet — buy a pass to get started',
                    style: TextStyle(color: Colors.white38)),
              ),
            ),
          ..._holdings.map((h) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                      child: Text(h.name.isNotEmpty ? h.name[0] : '?')),
                  title: Text(h.name),
                  subtitle: Text('${h.amountHeld} pass(es)'),
                  trailing: Text('\$${h.totalValueUsdc.toStringAsFixed(2)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              )),
        ],
      ),
    );
  }
}
