import 'package:flutter/foundation.dart';

/// قائمة الاختبار اليدوي — الشاشة والمُحاكي واختبار الـ1000 رسالة.
///
/// بتتفتح في حالتين بس: بناء تطوير (kDebugMode)، أو بناء مخصوص للاختبار
/// بيتعمل بمفتاح وقت الترجمة:
///   flutter build apk --release --dart-define=SHOW_TEST_MENU=true
///
/// في أي بناء تاني القيمة false وقت الترجمة، فالمنيو والشاشة بيتشالوا من
/// الـAPK خالص، والبناء العادي بيفضل زي ما هو بالحرف.
const bool kShowTestMenu =
    kDebugMode || const bool.fromEnvironment('SHOW_TEST_MENU');
