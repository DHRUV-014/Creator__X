import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/constants.dart';
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, {this.status});
  @override
  String toString() => message;
}

/// Thin HTTP client around the SocialFi FastAPI backend.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  final _storage = const FlutterSecureStorage();
  String? _token;

  static const _tokenKey = 'access_token';

  Future<String?> get token async {
    _token ??= await _storage.read(key: _tokenKey);
    return _token;
  }

  Future<bool> get isLoggedIn async => (await token) != null;

  Future<void> _saveToken(String t) async {
    _token = t;
    await _storage.write(key: _tokenKey, value: t);
  }

  Future<void> logout() async {
    _token = null;
    await _storage.delete(key: _tokenKey);
  }

  Uri _u(String path) => Uri.parse('${AppConstants.baseUrl}$path');

  Future<Map<String, String>> _authHeaders() async {
    final t = await token;
    return {
      'Content-Type': 'application/json',
      if (t != null) 'Authorization': 'Bearer $t',
    };
  }

  dynamic _decode(http.Response r) {
    final body = r.body.isEmpty ? null : jsonDecode(r.body);
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    String msg = 'Request failed (${r.statusCode})';
    if (body is Map && body['detail'] != null) msg = body['detail'].toString();
    if (body is Map && body['message'] != null) msg = body['message'].toString();
    throw ApiException(msg, status: r.statusCode);
  }

  // ---- Health -------------------------------------------------------------

  Future<String> health() async {
    final r = await http.get(_u('/')).timeout(const Duration(seconds: 10));
    final body = _decode(r);
    return (body is Map ? body['message']?.toString() : null) ?? 'OK';
  }

  // ---- Auth ---------------------------------------------------------------

  /// Exchanges a Google ID token (or the dev bypass token) for a backend
  /// access token via POST /auth/google, and stores it.
  Future<void> _exchangeGoogleToken(String idToken) async {
    final r = await http
        .post(_u('/auth/google'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'id_token': idToken}))
        .timeout(const Duration(seconds: 20));
    final body = _decode(r) as Map<String, dynamic>;
    final t = body['access_token']?.toString();
    if (t == null) throw ApiException('No access token returned');
    await _saveToken(t);
  }

  /// Logs in with a real Google ID token obtained from the google_sign_in flow.
  Future<void> googleLogin(String idToken) => _exchangeGoogleToken(idToken);

  /// Logs in using the backend's development bypass token (no Google needed).
  Future<void> devLogin() => _exchangeGoogleToken(AppConstants.devLoginToken);

  Future<UserProfile> me() async {
    final r = await http
        .get(_u('/auth/me'), headers: await _authHeaders())
        .timeout(const Duration(seconds: 15));
    return UserProfile.fromJson(_decode(r) as Map<String, dynamic>);
  }

  /// Links a (mock) wallet so the account can use trade endpoints.
  Future<void> linkWallet(String address) async {
    final r = await http
        .post(_u('/auth/link-wallet'),
            headers: await _authHeaders(),
            body: jsonEncode({'wallet_address': address}))
        .timeout(const Duration(seconds: 15));
    _decode(r);
  }

  // ---- Market -------------------------------------------------------------

  Future<MarketStatus> marketStatus() async {
    final r = await http
        .get(_u('/market/status'))
        .timeout(const Duration(seconds: 25));
    return MarketStatus.fromJson(_decode(r) as Map<String, dynamic>);
  }

  // ---- Creators -----------------------------------------------------------

  Future<List<CreatorSummary>> creators() async {
    final r = await http
        .get(_u('/creators'))
        .timeout(const Duration(seconds: 25));
    final body = _decode(r);
    if (body is! List) return [];
    return body
        .map((e) => CreatorSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CreatorDetail> creatorDetail(int id) async {
    final r = await http
        .get(_u('/creators/$id'))
        .timeout(const Duration(seconds: 25));
    return CreatorDetail.fromJson(_decode(r) as Map<String, dynamic>);
  }

  Future<List<Candle>> candles(int id) async {
    final r = await http
        .get(_u('/creators/$id/candles?tf=5m'))
        .timeout(const Duration(seconds: 25));
    final body = _decode(r);
    if (body is! List) return [];
    return body.map((e) => Candle.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<TradeQuote> quote({required int creatorId, required bool buy, int amount = 1}) async {
    final kind = buy ? 'buy' : 'sell';
    final r = await http
        .get(_u('/creators/$creatorId/quote/$kind?amount=$amount'))
        .timeout(const Duration(seconds: 25));
    return TradeQuote.fromJson(_decode(r) as Map<String, dynamic>, isBuy: buy);
  }

  // ---- Sentiment ----------------------------------------------------------

  Future<SentimentResult> analyzeSentiment(String channelId, {int maxComments = 15}) async {
    final r = await http
        .post(_u('/sentiment/analyze'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'channel_id': channelId, 'max_comments': maxComments}))
        .timeout(const Duration(seconds: 90));
    return SentimentResult.fromJson(_decode(r) as Map<String, dynamic>);
  }

  // ---- Portfolio ----------------------------------------------------------

  Future<List<Holding>> portfolio(String wallet) async {
    final r = await http
        .get(_u('/portfolio/$wallet'))
        .timeout(const Duration(seconds: 25));
    final body = _decode(r);
    if (body is! List) return [];
    return body.map((e) => Holding.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ---- Mock trades (no wallet signature needed) ---------------------------

  /// Simulated buy/sell via the backend mock endpoints — updates the off-chain
  /// MockPortfolio and broadcasts a price tick, without an on-chain tx.
  Future<String> mockTrade({
    required bool buy,
    required int creatorId,
    required String wallet,
    int amount = 1,
  }) async {
    final path = buy ? '/market/mock/buy' : '/market/mock/sell';
    final r = await http
        .post(_u(path),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'wallet_address': wallet,
              'creator_id': creatorId,
              'amount': amount,
            }))
        .timeout(const Duration(seconds: 25));
    final body = _decode(r);
    if (body is Map && body['status'] == 'error') {
      throw ApiException(body['message']?.toString() ?? 'Trade failed');
    }
    return (body is Map ? body['tx_hash']?.toString() : null) ?? 'ok';
  }

  Future<CreatorSentiment> creatorSentiment(int id) async {
    final r = await http
        .get(_u('/creators/$id/sentiment'))
        .timeout(const Duration(seconds: 25));
    return CreatorSentiment.fromJson(_decode(r) as Map<String, dynamic>);
  }

  Future<bool> sentimentModelLoaded() async {
    try {
      final r = await http
          .get(_u('/sentiment/model/status'))
          .timeout(const Duration(seconds: 15));
      final body = _decode(r);
      return body is Map && body['model_loaded'] == true;
    } catch (_) {
      return false;
    }
  }

  // ---- Creator Studio -----------------------------------------------------

  /// Registers the current user as a creator: deploys their token contract.
  /// Requires a linked wallet. This is a real on-chain deploy — can take a while.
  Future<RegisterResult> registerCreator(String youtubeChannelId) async {
    final r = await http
        .post(_u('/creators/register'),
            headers: await _authHeaders(),
            body: jsonEncode({'youtube_channel_id': youtubeChannelId}))
        .timeout(const Duration(seconds: 180));
    return RegisterResult.fromJson(_decode(r) as Map<String, dynamic>);
  }

  Future<CreatorEarnings> creatorEarnings() async {
    final r = await http
        .get(_u('/dashboard/earnings'), headers: await _authHeaders())
        .timeout(const Duration(seconds: 25));
    return CreatorEarnings.fromJson(_decode(r) as Map<String, dynamic>);
  }

  Future<List<CreatorTxn>> creatorTransactions() async {
    final r = await http
        .get(_u('/dashboard/transactions'), headers: await _authHeaders())
        .timeout(const Duration(seconds: 25));
    final body = _decode(r);
    if (body is! List) return [];
    return body.map((e) => CreatorTxn.fromJson(e as Map<String, dynamic>)).toList();
  }
}
