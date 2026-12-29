import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Capture browser URI before URL strategy initialization so /sync SSO
  // exchange tokens are never stripped on frame 1.
  final Uri initialUri = Uri.base;
  usePathUrlStrategy();
  runApp(SupportsApp(initialUri: initialUri));
}
