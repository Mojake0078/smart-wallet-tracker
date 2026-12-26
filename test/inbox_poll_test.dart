// الدوران على الطابور مش بيعمل استيراد فوق استيراد.
//
// ده أصل العيب اللي ظهر في التشغيل #270: المؤقّت الدوري كان بيبدأ استيراد كل
// ٥ ثواني حتى لو اللي قبله لسه مستني قفل قاعدة البيانات، فكل تكتة كانت بتحجز
// قراءة جديدة ومؤقّت مهلة عشر ثواني معاها. الاختبار الأول هنا هو الحالة نفسها
// بشكل مباشر: استيراد لسه ما خلصش، وبعدين تكتتين. المفروض مافيش استيراد تاني
// يبدأ. على الكود القديم كان هيبدأ تلاتة.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/inbox_poll.dart';

void main() {
  test('a tick does not stack on a run that has not finished', () async {
    final Completer<void> firstRun = Completer<void>();
    int started = 0;
    final InboxPoller poller = InboxPoller(const Duration(seconds: 5), () {
      started++;
      return firstRun.future;
    });

    // التكتة الأولى بتبدأ وبتفضل مستنية، زي قراءة قاعدة بيانات واقفة على القفل.
    unawaited(poller.tick());
    await Future<void>.delayed(Duration.zero);
    expect(poller.running, isTrue);

    // تكتتين ورا بعض والمؤقّت بيرن: المفروض يتخطوا.
    expect(await poller.tick(), isFalse);
    expect(await poller.tick(), isFalse);
    expect(started, 1, reason: 'مافيش استيراد تاني بيبدأ واللي قبله شغّال');

    firstRun.complete();
    await Future<void>.delayed(Duration.zero);
    expect(poller.running, isFalse);

    // بعد ما خلص، التكتة اللي بعدها بتشتغل عادي.
    expect(await poller.tick(), isTrue);
    expect(started, 2);
  });

  test('a closed poller never starts again', () async {
    int started = 0;
    final InboxPoller poller = InboxPoller(
      const Duration(seconds: 5),
      () async {
        started++;
      },
    );

    expect(await poller.tick(), isTrue);
    poller.close();
    expect(poller.closed, isTrue);

    expect(await poller.tick(), isFalse);
    expect(started, 1, reason: 'البوّابة المقفولة مش بتفتح تاني');

    // و start() بعد الإغلاق مش بيرجّع المؤقّت.
    poller.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(started, 1);
  });

  test('stop pauses the ticks and start resumes them', () async {
    int started = 0;
    final InboxPoller poller = InboxPoller(
      const Duration(milliseconds: 20),
      () async {
        started++;
      },
    );

    poller.start();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    final int whileRunning = started;
    expect(whileRunning, greaterThan(0));

    poller.stop();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(started, whileRunning, reason: 'بعد stop مافيش تكتات');

    poller.start();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(started, greaterThan(whileRunning));
    poller.close();
  });
}
