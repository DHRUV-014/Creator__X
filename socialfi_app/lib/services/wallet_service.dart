import 'package:http/http.dart' as http;
import 'package:reown_appkit/reown_appkit.dart';

import '../core/app_keys.dart';
import '../core/constants.dart';

/// Minimal ABIs for the only on-chain calls the app makes.
const String _usdcAbi = '''
[
  {"constant":false,"inputs":[{"name":"spender","type":"address"},{"name":"amount","type":"uint256"}],"name":"approve","outputs":[{"name":"","type":"bool"}],"stateMutability":"nonpayable","type":"function"},
  {"constant":true,"inputs":[{"name":"owner","type":"address"},{"name":"spender","type":"address"}],"name":"allowance","outputs":[{"name":"","type":"uint256"}],"stateMutability":"view","type":"function"},
  {"constant":true,"inputs":[{"name":"account","type":"address"}],"name":"balanceOf","outputs":[{"name":"","type":"uint256"}],"stateMutability":"view","type":"function"}
]
''';

const String _creatorTokenAbi = '''
[
  {"inputs":[{"internalType":"uint256","name":"amount","type":"uint256"}],"name":"buyPass","outputs":[],"stateMutability":"nonpayable","type":"function"},
  {"inputs":[{"internalType":"uint256","name":"amount","type":"uint256"}],"name":"sellPass","outputs":[],"stateMutability":"nonpayable","type":"function"},
  {"inputs":[],"name":"creatorWithdraw","outputs":[],"stateMutability":"nonpayable","type":"function"}
]
''';

/// Wraps Reown AppKit to connect a real wallet (MetaMask) over WalletConnect on
/// Base Sepolia, and to send the non-custodial trade transactions defined in
/// docs/FRONTEND_CONTRACT.md (approve → buyPass / sellPass), signed by the user.
class WalletService {
  WalletService._();
  static final WalletService instance = WalletService._();

  ReownAppKitModal? _modal;
  bool _networksRegistered = false;

  ReownAppKitModal? get modal => _modal;
  bool get isConnected => _modal?.isConnected ?? false;

  /// The connected EVM address (checksummed) or null if not connected.
  String? get address => _modal?.session?.getAddress(NetworkUtils.eip155);

  static const String _ns = 'eip155';

  void _registerBaseSepolia() {
    if (_networksRegistered) return;
    // This is a single-chain app. Drop every default eip155 network (their
    // built-in "Base Sepolia" also uses the wrong chainId 84531) and register
    // ONLY the real Base Sepolia (84532). This guarantees the WalletConnect
    // session is approved for eip155:84532 — otherwise requests fail with
    // "Unsupported chains" (5100).
    ReownAppKitModalNetworks.removeSupportedNetworks(_ns);
    ReownAppKitModalNetworks.addSupportedNetworks(_ns, [
      ReownAppKitModalNetworkInfo(
        name: 'Base Sepolia',
        chainId: '${AppConstants.chainId}', // 84532
        currency: 'ETH',
        rpcUrl: AppConstants.baseSepoliaRpc,
        explorerUrl: 'https://sepolia.basescan.org',
        isTestNetwork: false,
      ),
    ]);
    _networksRegistered = true;
  }

  bool _sessionSupportsBaseSepolia() {
    final chains = _modal?.session?.getApprovedChains(namespace: _ns) ?? [];
    return chains.contains(AppConstants.caip2Chain);
  }

  /// Builds and initialises the modal once. Uses the app-wide navigator context
  /// so the modal keeps working across screen navigations.
  Future<void> init() async {
    if (_modal != null) return;
    _registerBaseSepolia();
    final ctx = appNavigatorKey.currentContext;
    if (ctx == null) {
      throw StateError('Navigator context not ready for wallet init');
    }
    _modal = ReownAppKitModal(
      context: ctx,
      projectId: AppConstants.reownProjectId,
      metadata: const PairingMetadata(
        name: 'CreatorX',
        description: 'Trade your favourite creators',
        url: 'https://creatorx.app',
        icons: ['https://avatars.githubusercontent.com/u/37784886'],
        redirect: Redirect(native: 'creatorx://', universal: null),
      ),
      // Require Base Sepolia so the wallet can't approve a session that omits
      // it (which caused "Unsupported chains eip155:84532" / 5100 at trade time).
      requiredNamespaces: const {
        'eip155': RequiredNamespace(
          chains: ['eip155:84532'],
          methods: [
            'eth_sendTransaction',
            'personal_sign',
            'eth_signTypedData_v4',
            'wallet_switchEthereumChain',
            'wallet_addEthereumChain',
          ],
          events: ['chainChanged', 'accountsChanged'],
        ),
      },
    );
    await _modal!.init();
    // A session restored from storage that predates the single-chain config may
    // not include eip155:84532 → drop it so the user reconnects cleanly.
    if (_modal!.isConnected && !_sessionSupportsBaseSepolia()) {
      try {
        await _modal!.disconnect();
      } catch (_) {}
    }
  }

  /// Opens the AppKit modal so the user can pick & connect MetaMask.
  Future<void> connect() async {
    final m = _modal;
    if (m == null) throw StateError('WalletService.init() not called');
    // Clean slate: drop any session that doesn't include Base Sepolia so the
    // wallet must re-approve a fresh session that includes eip155:84532.
    if (m.isConnected && !_sessionSupportsBaseSepolia()) {
      try {
        await m.disconnect();
      } catch (_) {}
    }
    await m.openModalView();
    // ignore: avoid_print
    print('[WalletService] connected=${m.isConnected} approvedChains='
        '${m.session?.getApprovedChains(namespace: _ns)} '
        'selectedChain=${m.selectedChain?.chainId}');
  }

  /// True only if currently connected AND the session can service Base Sepolia.
  bool get isReadyForTrades => isConnected && _sessionSupportsBaseSepolia();

  Future<void> disconnect() async {
    await _modal?.disconnect();
  }

  DeployedContract _contract(String abi, String name, String addr) =>
      DeployedContract(
        ContractAbi.fromJson(abi, name),
        EthereumAddress.fromHex(addr),
      );

  // Read-only RPC client (no wallet needed for view calls). Using the wallet's
  // requestReadContract requires a "selected chain" which isn't always set;
  // reading straight from the Base Sepolia RPC is simpler and more reliable.
  Web3Client? _readClient;
  Web3Client get _read =>
      _readClient ??= Web3Client(AppConstants.baseSepoliaRpc, http.Client());

  /// Reads USDC allowance(owner=user, spender=creator token contract) via RPC.
  Future<BigInt> usdcAllowance(String spenderTokenContract) async {
    final c = _contract(_usdcAbi, 'USDC', AppConstants.usdcAddress);
    final res = await _read.call(
      contract: c,
      function: c.function('allowance'),
      params: [
        EthereumAddress.fromHex(address!),
        EthereumAddress.fromHex(spenderTokenContract),
      ],
    );
    return res.first as BigInt;
  }

  /// Sends USDC approve(spender=creator token contract, amount). Returns tx hash.
  Future<dynamic> approveUsdc(String spenderTokenContract, BigInt amount) {
    final m = _modal!;
    return m.requestWriteContract(
      topic: m.session!.topic,
      chainId: AppConstants.caip2Chain,
      deployedContract: _contract(_usdcAbi, 'USDC', AppConstants.usdcAddress),
      functionName: 'approve',
      transaction: Transaction(from: EthereumAddress.fromHex(address!)),
      parameters: [EthereumAddress.fromHex(spenderTokenContract), amount],
    );
  }

  Future<dynamic> buyPass(String tokenContract, int amount) {
    final m = _modal!;
    return m.requestWriteContract(
      topic: m.session!.topic,
      chainId: AppConstants.caip2Chain,
      deployedContract: _contract(_creatorTokenAbi, 'CreatorToken', tokenContract),
      functionName: 'buyPass',
      transaction: Transaction(from: EthereumAddress.fromHex(address!)),
      parameters: [BigInt.from(amount)],
    );
  }

  Future<dynamic> sellPass(String tokenContract, int amount) {
    final m = _modal!;
    return m.requestWriteContract(
      topic: m.session!.topic,
      chainId: AppConstants.caip2Chain,
      deployedContract: _contract(_creatorTokenAbi, 'CreatorToken', tokenContract),
      functionName: 'sellPass',
      transaction: Transaction(from: EthereumAddress.fromHex(address!)),
      parameters: [BigInt.from(amount)],
    );
  }

  /// Non-custodial creator fee withdrawal — must be signed by the creatorWallet.
  Future<dynamic> creatorWithdraw(String tokenContract) {
    final m = _modal!;
    return m.requestWriteContract(
      topic: m.session!.topic,
      chainId: AppConstants.caip2Chain,
      deployedContract: _contract(_creatorTokenAbi, 'CreatorToken', tokenContract),
      functionName: 'creatorWithdraw',
      transaction: Transaction(from: EthereumAddress.fromHex(address!)),
      parameters: const [],
    );
  }
}
