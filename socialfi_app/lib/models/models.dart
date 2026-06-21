/// Data models mapped to the *actual* backend response shapes
/// (verified against the running FastAPI service, which differs from
/// docs/FRONTEND_CONTRACT.md in field names).

double _toDouble(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

/// Profile from GET /auth/me
class UserProfile {
  final int userId;
  final String? displayName;
  final String? email;
  final String? walletAddress;
  final bool isCreator;
  final CreatorProfile? creatorProfile;

  UserProfile({
    required this.userId,
    this.displayName,
    this.email,
    this.walletAddress,
    required this.isCreator,
    this.creatorProfile,
  });

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        userId: _toInt(j['user_id']),
        displayName: j['display_name']?.toString(),
        email: j['email']?.toString(),
        walletAddress: j['wallet_address']?.toString(),
        isCreator: j['is_creator'] == true,
        creatorProfile: j['creator_profile'] is Map
            ? CreatorProfile.fromJson(
                (j['creator_profile'] as Map).cast<String, dynamic>())
            : null,
      );
}

/// Nested creator_profile inside GET /auth/me when the user is a creator.
class CreatorProfile {
  final String? tokenContract;
  final int tier;
  final String tierName;
  final int basePriceMicroUsdc;
  final String? youtubeChannelId;
  final int subscriberCount;

  CreatorProfile({
    this.tokenContract,
    required this.tier,
    required this.tierName,
    required this.basePriceMicroUsdc,
    this.youtubeChannelId,
    required this.subscriberCount,
  });

  double get basePriceUsdc => basePriceMicroUsdc / 1e6;

  factory CreatorProfile.fromJson(Map<String, dynamic> j) => CreatorProfile(
        tokenContract: j['token_contract']?.toString(),
        tier: _toInt(j['tier']),
        tierName: (j['tier_name'] ?? '').toString(),
        basePriceMicroUsdc: _toInt(j['base_price_usdc']),
        youtubeChannelId: j['youtube_channel_id']?.toString(),
        subscriberCount: _toInt(j['subscriber_count']),
      );
}

/// Item from GET /creators  -> {id, name, tier, price, aiModifierBps, contractAddress}
class CreatorSummary {
  final int id;
  final String name;
  final int tier;
  final int priceMicroUsdc; // 6 decimals
  final int aiModifierBps;
  final String? contractAddress;

  CreatorSummary({
    required this.id,
    required this.name,
    required this.tier,
    required this.priceMicroUsdc,
    required this.aiModifierBps,
    this.contractAddress,
  });

  double get priceUsdc => priceMicroUsdc / 1e6;
  double get aiModifier => aiModifierBps / 10000.0;

  factory CreatorSummary.fromJson(Map<String, dynamic> j) => CreatorSummary(
        id: _toInt(j['id']),
        name: (j['name'] ?? 'Unknown').toString(),
        tier: _toInt(j['tier']),
        priceMicroUsdc: _toInt(j['price']),
        aiModifierBps: _toInt(j['aiModifierBps']),
        contractAddress: j['contractAddress']?.toString(),
      );
}

/// GET /creators/{id} -> {id, name, wallet, youtubeId, subscribers, tier, contractAddress, onChainData{...}}
class CreatorDetail {
  final int id;
  final String name;
  final String? wallet;
  final String? youtubeId;
  final int subscribers;
  final int tier;
  final String? contractAddress;
  final int priceMicroUsdc;
  final int aiModifierBps;
  final int currentSupply;

  CreatorDetail({
    required this.id,
    required this.name,
    this.wallet,
    this.youtubeId,
    required this.subscribers,
    required this.tier,
    this.contractAddress,
    required this.priceMicroUsdc,
    required this.aiModifierBps,
    required this.currentSupply,
  });

  double get priceUsdc => priceMicroUsdc / 1e6;

  factory CreatorDetail.fromJson(Map<String, dynamic> j) {
    final onChain = (j['onChainData'] as Map?)?.cast<String, dynamic>() ?? {};
    return CreatorDetail(
      id: _toInt(j['id']),
      name: (j['name'] ?? 'Unknown').toString(),
      wallet: j['wallet']?.toString(),
      youtubeId: j['youtubeId']?.toString(),
      subscribers: _toInt(j['subscribers']),
      tier: _toInt(j['tier']),
      contractAddress: j['contractAddress']?.toString(),
      priceMicroUsdc: _toInt(onChain['price']),
      aiModifierBps: _toInt(onChain['aiModifierBps']),
      currentSupply: _toInt(onChain['currentSupply']),
    );
  }
}

/// GET /creators/{id}/candles -> [{time, open, high, low, close, volume}]
class Candle {
  final int time; // unix seconds
  final double open;
  final double high;
  final double low;
  final double close;

  Candle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
  });

  factory Candle.fromJson(Map<String, dynamic> j) => Candle(
        time: _toInt(j['time']),
        open: _toDouble(j['open']),
        high: _toDouble(j['high']),
        low: _toDouble(j['low']),
        close: _toDouble(j['close']),
      );
}

/// GET /market/status -> {market_open: bool}
class MarketStatus {
  final bool isOpen;
  MarketStatus({required this.isOpen});
  factory MarketStatus.fromJson(Map<String, dynamic> j) =>
      MarketStatus(isOpen: j['market_open'] == true);
}

/// GET /creators/{id}/quote/buy  -> {total_cost, fee, price_without_fee}
/// GET /creators/{id}/quote/sell -> {total_return, fee, net}
class TradeQuote {
  final bool isBuy;
  final int totalMicroUsdc; // total_cost (buy) or total_return (sell)
  final int feeMicroUsdc;

  TradeQuote({required this.isBuy, required this.totalMicroUsdc, required this.feeMicroUsdc});

  double get totalUsdc => totalMicroUsdc / 1e6;
  double get feeUsdc => feeMicroUsdc / 1e6;

  factory TradeQuote.fromJson(Map<String, dynamic> j, {required bool isBuy}) => TradeQuote(
        isBuy: isBuy,
        totalMicroUsdc: _toInt(isBuy ? j['total_cost'] : j['total_return']),
        feeMicroUsdc: _toInt(j['fee']),
      );
}

/// POST /sentiment/analyze response.
class SentimentResult {
  final bool demoMode;
  final String channelName;
  final int subscribers;
  final String tierName;
  final int fetched;
  final List<String> sample;
  final int modifierBps;
  final double modifierFloat;
  final String signal;
  final String signalLabel;

  SentimentResult({
    required this.demoMode,
    required this.channelName,
    required this.subscribers,
    required this.tierName,
    required this.fetched,
    required this.sample,
    required this.modifierBps,
    required this.modifierFloat,
    required this.signal,
    required this.signalLabel,
  });

  factory SentimentResult.fromJson(Map<String, dynamic> j) {
    final ch = (j['channel'] as Map?)?.cast<String, dynamic>() ?? {};
    final cm = (j['comments'] as Map?)?.cast<String, dynamic>() ?? {};
    final s = (j['sentiment'] as Map?)?.cast<String, dynamic>() ?? {};
    return SentimentResult(
      demoMode: j['demo_mode'] == true,
      channelName: (ch['name'] ?? '').toString(),
      subscribers: _toInt(ch['subscribers']),
      tierName: (ch['tier_name'] ?? '').toString(),
      fetched: _toInt(cm['fetched']),
      sample: ((cm['sample'] as List?) ?? []).map((e) => e.toString()).toList(),
      modifierBps: _toInt(s['modifier_bps']),
      modifierFloat: _toDouble(s['modifier_float']),
      signal: (s['signal'] ?? 'neutral').toString(),
      signalLabel: (s['signal_label'] ?? '').toString(),
    );
  }
}

/// GET /portfolio/{wallet} -> [{creatorId, name, amountHeld, currentPriceUsdc, totalValueUsdc, contractAddress}]
class Holding {
  final int creatorId;
  final String name;
  final int amountHeld;
  final int currentPriceMicroUsdc;
  final int totalValueMicroUsdc;

  Holding({
    required this.creatorId,
    required this.name,
    required this.amountHeld,
    required this.currentPriceMicroUsdc,
    required this.totalValueMicroUsdc,
  });

  double get totalValueUsdc => totalValueMicroUsdc / 1e6;

  factory Holding.fromJson(Map<String, dynamic> j) => Holding(
        creatorId: _toInt(j['creatorId']),
        name: (j['name'] ?? 'Unknown').toString(),
        amountHeld: _toInt(j['amountHeld']),
        currentPriceMicroUsdc: _toInt(j['currentPriceUsdc']),
        totalValueMicroUsdc: _toInt(j['totalValueUsdc']),
      );
}

/// POST /creators/register -> {status, token_contract, tier, base_price_usdc, k_value, subscribers}
class RegisterResult {
  final String tokenContract;
  final int tier;
  final int basePriceMicroUsdc;
  final int subscribers;

  RegisterResult({
    required this.tokenContract,
    required this.tier,
    required this.basePriceMicroUsdc,
    required this.subscribers,
  });

  factory RegisterResult.fromJson(Map<String, dynamic> j) => RegisterResult(
        tokenContract: (j['token_contract'] ?? '').toString(),
        tier: _toInt(j['tier']),
        basePriceMicroUsdc: _toInt(j['base_price_usdc']),
        subscribers: _toInt(j['subscribers']),
      );
}

/// GET /dashboard/earnings -> {earnings_usdc}
class CreatorEarnings {
  final int earningsMicroUsdc;
  CreatorEarnings({required this.earningsMicroUsdc});
  double get earningsUsdc => earningsMicroUsdc / 1e6;
  factory CreatorEarnings.fromJson(Map<String, dynamic> j) =>
      CreatorEarnings(earningsMicroUsdc: _toInt(j['earnings_usdc']));
}

/// Item from GET /dashboard/transactions
class CreatorTxn {
  final String eventType;
  final String? txHash;
  final int priceMicroUsdc;
  final int supply;
  final int timestamp;

  CreatorTxn({
    required this.eventType,
    this.txHash,
    required this.priceMicroUsdc,
    required this.supply,
    required this.timestamp,
  });

  double get priceUsdc => priceMicroUsdc / 1e6;

  factory CreatorTxn.fromJson(Map<String, dynamic> j) => CreatorTxn(
        eventType: (j['event_type'] ?? '').toString(),
        txHash: j['tx_hash']?.toString(),
        priceMicroUsdc: _toInt(j['price_usdc']),
        supply: _toInt(j['supply']),
        timestamp: _toInt(j['timestamp']),
      );
}

/// GET /creators/{id}/sentiment -> {modifier_bps, raw_score, comment_sample, computed_at?}
class CreatorSentiment {
  final int modifierBps;
  final double rawScore;
  final int commentSample;

  CreatorSentiment({
    required this.modifierBps,
    required this.rawScore,
    required this.commentSample,
  });

  /// Multiplier form, e.g. 11500 bps -> 1.15x
  double get modifier => modifierBps / 10000.0;

  factory CreatorSentiment.fromJson(Map<String, dynamic> j) => CreatorSentiment(
        modifierBps: _toInt(j['modifier_bps']),
        rawScore: _toDouble(j['raw_score']),
        commentSample: _toInt(j['comment_sample']),
      );
}
