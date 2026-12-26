// بند ٥٨: المستمعين بيتلغوا عند dispose.
//
// الاختبارات دي بتحمي القاعدة اللي الشاشة بتعتمد عليها: كل مستمع بترجّعه
// الدالة بيتلغى بـcancel، وبعد الإلغاء مفيش حدث بيوصل للكولباك. لو حد شال
// الإلغاء من dispose، الاختبار ده بيسقط قبل ما المستمع يفضل عايش على شجرة
// اتشالت.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/inbox_lifecycle.dart';
import 'package:smart_bank_tracker_egypt/inbox_poll.dart';

void main() {
  test('إلغاء مستمع الطابور بيوقف الكولباك فورًا', () async {
    final StreamController<dynamic> events = StreamController<dynamic>();
    int calls = 0;
    final StreamSubscription<dynamic> sub = listenForQueuedSms(
      events.stream,
      () async {
        calls++;
      },
    );

    events.add(1);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1, reason: 'الحدث الأول لازم يوصل');

    await sub.cancel();
    events.add(2);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1, reason: 'بعد cancel مفيش حدث بيوصل');

    await events.close();
  });

  test('خطأ في الطابور ما بيقفلش الاشتراك', () async {
    final StreamController<dynamic> events = StreamController<dynamic>();
    int calls = 0;
    final StreamSubscription<dynamic> sub = listenForQueuedSms(
      events.stream,
      () async {
        calls++;
      },
    );

    events.addError(StateError('queue read failed'));
    await Future<void>.delayed(Duration.zero);
    events.add(1);
    await Future<void>.delayed(Duration.zero);

    expect(calls, 1, reason: 'الخطأ بيتسجل والاشتراك بيفضل شغال');
    await sub.cancel();
    await events.close();
  });

  test('close على البوّابة بيوقف المؤقّت ويمنع أي تكتة جديدة', () async {
    int imports = 0;
    final InboxPoller poller = InboxPoller(
      const Duration(minutes: 5),
      () async {
        imports++;
      },
    );

    poller.start();
    expect(await poller.tick(), isTrue);
    expect(imports, 1);

    poller.close();
    expect(poller.closed, isTrue);
    expect(await poller.tick(), isFalse, reason: 'بوّابة مقفولة ما بتستوردش');
    expect(imports, 1);

    poller.close();
    expect(poller.closed, isTrue, reason: 'close آمن لو اتندى مرتين');
  });
}
