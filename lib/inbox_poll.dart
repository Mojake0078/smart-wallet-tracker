// الدوران على طابور الرسائل كل فترة، من غير ما يتراكم شغل فوق شغل.
//
// الشكل القديم كان مؤقّت دوري بيبدأ استيراد كل ٥ ثواني بغض النظر عن اللي قبله
// خلص ولا لسه. لو قاعدة البيانات مشغولة (نسخة احتياطية، أو كتابة رسالة جديدة،
// أو مقارنة صورة تقيلة في الاختبار)، القراءة الأولى تستنى القفل، والثانية
// والثالثة يستنّوا وراها، وكل واحدة فيهم بتحجز مؤقّت مهلة العشر ثواني بتاع
// sqflite. على الجهاز ده بيبان تكتكة، والاختبار بيبان «مؤقّت لسه شغال» في
// لحظة القفل.
//
// الحل: علامة واحدة. لو فيه استيراد شغّال، التكتة اللي بعدها بتتخطى، مش
// بتتراكم. ولما الودجت يتمسح، البوّابة بتتقفل نهائياً فمافيش تكتة جديدة تبدأ
// على شجرة اتشالت.
import 'dart:async';

typedef InboxImport = Future<void> Function();

class InboxPoller {
  InboxPoller(this.interval, this._import);

  /// المسافة بين التكتات.
  final Duration interval;

  final InboxImport _import;

  Timer? _timer;
  bool _running = false;
  bool _closed = false;

  /// فيه استيراد شغّال دلوقتي؟
  bool get running => _running;

  /// البوّابة اتقفلت خلاص (الودجت اتمسح)؟
  bool get closed => _closed;

  /// بيبدأ المؤقّت الدوري. لو البوّابة مقفولة، مش بيعمل حاجة.
  void start() {
    if (_closed) return;
    _timer?.cancel();
    _timer = Timer.periodic(interval, (Timer _) => unawaited(tick()));
  }

  /// تكتة واحدة. مكشوفة عشان الاختبار يقدر يمشيها من غير ساعة حقيقية.
  ///
  /// لو فيه استيراد شغّال أو البوّابة مقفولة، التكتة بتتخطى وبترجّع false.
  Future<bool> tick() async {
    if (_closed || _running) return false;
    _running = true;
    try {
      await _import();
      return true;
    } finally {
      _running = false;
    }
  }

  /// بيوقف المؤقّت بس. البوّابة تفضل مفتوحة عشان التطبيق يرجع يشتغل لما
  /// يرجع للمقدمة.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// بيوقف وبيقفل نهائياً: صاحب البوّابة اتمسح، فمافيش تكتة تبدأ تاني.
  void close() {
    _closed = true;
    stop();
  }
}
