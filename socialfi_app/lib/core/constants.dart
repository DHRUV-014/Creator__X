/// Central app configuration. Nothing network-related is hardcoded elsewhere.
class AppConstants {
  /// Android emulator reaches the host machine's localhost via 10.0.2.2.
  /// (Use http://localhost:8000 for web/desktop, http://<LAN-IP>:8000 for a
  /// physical device.)
  static const String baseUrl = "http://10.0.2.2:8000";

  /// Same host, websocket scheme.
  static String get wsUrl => "ws://10.0.2.2:8000/ws/market";

  // Reown (WalletConnect) AppKit project ID — from https://cloud.reown.com.
  // PASTE YOUR PROJECT ID HERE (public client id, safe to commit for dev):
  static const String reownProjectId = "aa90cfc1a476fba0d6c24d910a8df9fd";

  // Web3 / chain constants (Base Sepolia testnet) — from docs/FRONTEND_CONTRACT.md
  static const int chainId = 84532;
  /// CAIP-2 chain id used by WalletConnect/AppKit ("eip155:84532").
  static String get caip2Chain => "eip155:$chainId";
  static const String usdcAddress = "0x036CbD53842c5426634e7929541eC2318f3dCF7e";
  static const String factoryAddress = "0x8a502ad779b0153da45f4862f3599adfb034a03e";
  static const int usdcDecimals = 6;
  /// Base Sepolia JSON-RPC (matches backend BASE_SEPOLIA_RPC).
  static const String baseSepoliaRpc = "https://sepolia.base.org";

  /// Dev login bypass token recognised by the backend's POST /auth/google.
  static const String devLoginToken = "dev-test-token";

  /// Google **Web** OAuth client ID (from android/app/google-services.json and
  /// the backend's GOOGLE_CLIENT_ID). Passed to google_sign_in as the
  /// `serverClientId` so the returned ID token's audience matches what the
  /// backend verifies in POST /auth/google.
  static const String googleServerClientId =
      "676608963783-lj65rofce0ddiov658m38gfh92meosfl.apps.googleusercontent.com";

  /// A mock wallet used for the mock-trade endpoints when no real wallet is linked.
  static const String mockWallet = "0xDEV0000000000000000000000000000000000001";

  static const Map<int, String> tierNames = {0: "Micro", 1: "Mid", 2: "Star"};
}
