// A message that arrives while the app is open must not wait for a restart.
// The receiver only enqueues (SmsReceiver.kt persistSmsBatch), so the app has
// to drain the queue when it returns to the foreground.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

void main() {
  test('returning to the foreground drains the SMS queue', () {
    expect(shouldDrainInboxOnLifecycle(AppLifecycleState.resumed), isTrue);
  });

  test('other lifecycle states do not drain the queue', () {
    expect(shouldDrainInboxOnLifecycle(AppLifecycleState.inactive), isFalse);
    expect(shouldDrainInboxOnLifecycle(AppLifecycleState.paused), isFalse);
    expect(shouldDrainInboxOnLifecycle(AppLifecycleState.hidden), isFalse);
    expect(shouldDrainInboxOnLifecycle(AppLifecycleState.detached), isFalse);
  });
}
