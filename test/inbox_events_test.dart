// A message that arrives while the app is open must be imported and shown
// without any lifecycle change: the native receiver emits on the queue channel
// and the app imports on that event.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

void main() {
  test('every queue event triggers an import', () async {
    final StreamController<dynamic> events = StreamController<dynamic>();
    var calls = 0;
    final StreamSubscription<dynamic> sub = listenForQueuedSms(
      events.stream,
      () async => calls++,
    );

    events.add(null);
    events.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(calls, 2);
    await sub.cancel();
    await events.close();
  });

  test('a stream error does not stop later events from importing', () async {
    final StreamController<dynamic> events = StreamController<dynamic>();
    var calls = 0;
    final StreamSubscription<dynamic> sub = listenForQueuedSms(
      events.stream,
      () async => calls++,
    );

    events.addError(StateError('engine went away'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    events.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(calls, 1);
    await sub.cancel();
    await events.close();
  });
}
