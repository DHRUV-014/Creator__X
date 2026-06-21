import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';

/// Runs the YouTube + RoBERTa sentiment pipeline (POST /sentiment/analyze).
class SentimentTab extends StatefulWidget {
  const SentimentTab({super.key});

  @override
  State<SentimentTab> createState() => _SentimentTabState();
}

class _SentimentTabState extends State<SentimentTab> {
  final _controller =
      TextEditingController(text: 'UC_x5XG1OV2P6uZZ5FSM9Ttw');
  SentimentResult? _result;
  bool _loading = false;
  String? _error;

  Future<void> _analyze() async {
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final r = await ApiService.instance.analyzeSentiment(_controller.text.trim());
      setState(() => _result = r);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('AI Sentiment Analysis',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('RoBERTa NLP on a channel’s YouTube comments → price modifier.',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          decoration: const InputDecoration(
            labelText: 'YouTube Channel ID',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _loading ? null : _analyze,
          icon: _loading
              ? const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.psychology),
          label: Text(_loading ? 'Analyzing…' : 'Run Analysis'),
          style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14)),
        ),
        const SizedBox(height: 20),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        if (_result != null) SentimentResultView(result: _result!),
      ],
    );
  }
}

Color sentimentSignalColor(String signal) {
  switch (signal) {
    case 'positive':
      return Colors.green;
    case 'negative':
      return Colors.red;
    default:
      return Colors.orange;
  }
}

/// Reusable rendering of a [SentimentResult] (used by the Sentiment tab and the
/// Creator Studio onboarding preview).
class SentimentResultView extends StatelessWidget {
  final SentimentResult result;
  const SentimentResultView({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final r = result;
    final color = sentimentSignalColor(r.signal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (r.demoMode)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8)),
            child: const Text('Demo mode — YouTube data unavailable, ran on sample comments',
                style: TextStyle(color: Colors.orange, fontSize: 12)),
          ),
        Text(r.channelName.isEmpty ? 'Channel' : r.channelName,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text('${r.subscribers} subscribers • ${r.tierName} tier',
            style: const TextStyle(color: Colors.white54)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${r.modifierFloat.toStringAsFixed(3)}×',
                      style: TextStyle(
                          fontSize: 32, fontWeight: FontWeight.bold, color: color)),
                  Text('AI price modifier (${r.modifierBps} bps)',
                      style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
              const Spacer(),
              Icon(
                  r.signal == 'positive'
                      ? Icons.trending_up
                      : r.signal == 'negative'
                          ? Icons.trending_down
                          : Icons.trending_flat,
                  color: color,
                  size: 40),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(r.signalLabel, style: TextStyle(color: color)),
        const SizedBox(height: 16),
        Text('Comments analyzed: ${r.fetched}',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ...r.sample.map((c) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('“$c”',
                  style: const TextStyle(color: Colors.white60, fontSize: 13)),
            )),
      ],
    );
  }
}
