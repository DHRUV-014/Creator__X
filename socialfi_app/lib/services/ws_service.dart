import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/constants.dart';

/// Subscribes to ws://host/ws/market for live tick/candle/sentiment updates
/// for a single creator.
class MarketSocket {
  WebSocketChannel? _channel;

  /// Opens the socket and subscribes to [creatorId]. Returns a broadcast
  /// stream of decoded JSON messages ({type, creator_id, data}).
  Stream<Map<String, dynamic>> connect(int creatorId) {
    final ch = WebSocketChannel.connect(Uri.parse(AppConstants.wsUrl));
    _channel = ch;
    ch.sink.add(jsonEncode({'action': 'subscribe', 'creator_id': creatorId}));
    return ch.stream.map((raw) {
      try {
        final decoded = jsonDecode(raw.toString());
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (_) {}
      return <String, dynamic>{};
    });
  }

  void dispose() {
    _channel?.sink.close();
    _channel = null;
  }
}
