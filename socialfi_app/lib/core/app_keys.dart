import 'package:flutter/widgets.dart';

/// App-wide navigator key. Used as a stable [BuildContext] source for things
/// that outlive individual screens (e.g. the Reown AppKit modal), so the wallet
/// modal keeps working after navigating between screens.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
