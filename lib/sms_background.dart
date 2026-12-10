import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'main.dart' show DatabaseService;

/// Entry point for the headless engine that SmsReceiver starts when a bank SMS
/// arrives while the app is not running.
///
/// It writes through DatabaseService.processIncomingSms, so the parsing and the
/// duplicate rules are exactly the ones the app uses; the only difference is
/// that there is no UI to refresh afterwards.
const MethodChannel _channel = MethodChannel('smart_wallet/sms_background');

@pragma('vm:entry-point')
Future<void> smsBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final List<dynamic> pending =
        await _channel.invokeMethod<List<dynamic>>('takePending') ?? <dynamic>[];
    for (final item in pending) {
      if (item is! Map) continue;
      final sender = item['sender'] as String?;
      final body = item['body'] as String?;
      if (sender == null || body == null) continue;
      // Another process may hold the database for a moment right after the
      // app is killed; a short retry is enough and beats dropping the message.
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          await DatabaseService.instance.processIncomingSms(sender, body);
          break;
        } catch (_) {
          if (attempt == 2) break;
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
      }
    }
  } finally {
    try {
      await _channel.invokeMethod<void>('finished');
    } catch (_) {
      // the engine is torn down by the receiver either way
    }
  }
}
