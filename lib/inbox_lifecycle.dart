// دورة حياة صندوق الرسائل: الاستماع لطابور الرسايل وقرار سحب الطابور
// لما التطبيق يرجع للمقدمة. اتقالوا من lib/main.dart في بند ٥٦ مرحلة ٦
// زي ما هم، وmain بيعمل import+export.

import 'dart:async';

import 'package:flutter/widgets.dart';

StreamSubscription<dynamic> listenForQueuedSms(
  Stream<dynamic> events,
  Future<void> Function() onMessage,
) {
  return events.listen(
    (dynamic _) => unawaited(onMessage()),
    onError: (Object error) {
      debugPrint('SMS queue event stream error: $error');
    },
  );
}

/// True when returning to the foreground should drain the SMS queue.
///
/// The receiver only enqueues: while the app runs, nothing drains the queue, so
/// a bank message that arrives with the app open would wait for a restart.
bool shouldDrainInboxOnLifecycle(AppLifecycleState state) =>
    state == AppLifecycleState.resumed;
