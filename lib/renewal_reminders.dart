// التذكير قبل تجديد الاشتراك: الحساب بس، من غير أي بلجن.
//
// التطبيق ماكانش فيه إشعارات محلية أصلاً (عنده قارئ إشعارات بس)، فالتذكير ده
// حاجة جديدة من أولها. الملف هنا بيجاوب سؤال واحد: «إمتى المفروض التنبيه
// يتبعت، ومين الاشتراكات اللي ليها تنبيه؟» — والملف اللي جنبه
// (lib/renewal_notifications.dart) هو اللي بيكلّم النظام فعلاً.
//
// ليه مفصولين: عشان الاختبار يثبت القرارات دي من غير ما يحتاج جهاز ولا إذن
// إشعارات. أي منطق بيتلمس البلجن مش بيتختبر، والمنطق اللي هنا هو اللي بيقرر.
//
// القواعد:
//  • التذكير بيتبعت الساعة ٩ الصبح بتوقيت الجهاز، قبل الخصم بعدد الأيام
//    اللي المستخدم اختاره (يومين افتراضياً، زي تذكير القسط).
//  • مفيش تنبيه في الماضي: لو وقته فات (الخصم بكرة والتذكير كان المفروض قبل
//    تلات أيام)، مفيش تنبيه — بدل ما التطبيق يبعت تنبيه فوراً بمجرد ما
//    المستخدم يفتح الشاشة ويبقى شكله عطل.
//  • الاشتراك الموقوف أو اللي اتشال أو اللي المستخدم قافل تذكيره: مفيش تنبيه.
//  • تذكير واحد لكل اشتراك. المعرّف محسوب من رقم الاشتراك
//    (`subscriptionReminderId`)، فإعادة الجدولة بتستبدل اللي قبله ومابيتكررش.
import 'instalments.dart';
import 'money_format.dart';

/// ساعة التذكير بتوقيت الجهاز.
const int kReminderHour = 9;

const int kDefaultReminderDaysBefore = 2;

/// الأيام اللي المستخدم بيختار منها قبل الخصم.
const List<int> kReminderDaysOptions = <int>[1, 2, 3, 7];

/// الحد الأعلى المقبول لو رقم جاي من الداتابيز بايظ.
const int kMaxReminderDaysBefore = 30;

/// تذكير واحد جاهز للجدولة.
class PlannedReminder {
  const PlannedReminder({
    required this.subscriptionId,
    required this.at,
    required this.title,
    required this.body,
  });

  final int subscriptionId;
  final DateTime at;
  final String title;
  final String body;
}

/// معرّف التنبيه عند النظام. مشتق من رقم الاشتراك عشان يبقى واحد لكل اشتراك
/// ومحتاجش عمود في الداتابيز؛ و`subscriptions` بترقيم AUTOINCREMENT فالأرقام
/// مابتتكررش بعد الحذف.
int subscriptionReminderId(int subscriptionId) => 73000 + subscriptionId;

/// وقت التذكير لاشتراك واحد، أو `null` لو مفيش تذكير في المستقبل.
DateTime? reminderTimeFor({
  required DateTime? dueAt,
  required int daysBefore,
  required DateTime now,
}) {
  if (dueAt == null) return null;
  final int days = daysBefore.clamp(0, kMaxReminderDaysBefore);
  final DateTime day = DateTime(dueAt.year, dueAt.month, dueAt.day);
  final DateTime target = day.subtract(Duration(days: days));
  final DateTime at = DateTime(
    target.year,
    target.month,
    target.day,
    kReminderHour,
  );
  // `isAfter` مش `!isBefore`: تنبيه وقته دلوقتي بالظبط مش مفيد، وبيتحسب فات.
  if (!at.isAfter(now)) return null;
  return at;
}

bool _enabled(Map<String, dynamic> row) {
  final Object? column = row['enabled'];
  return column == null || (column as num).toInt() != 0;
}

bool _reminderEnabled(Map<String, dynamic> row) {
  final Object? column = row['reminder_enabled'];
  return column != null && (column as num).toInt() != 0;
}

int reminderDaysOf(Map<String, dynamic> row) {
  final int? days = (row['reminder_days_before'] as num?)?.toInt();
  if (days == null || days < 0) return kDefaultReminderDaysBefore;
  return days.clamp(0, kMaxReminderDaysBefore);
}

/// نص التنبيه. المبلغ والتاريخ مكتوبين صريح، مش «اشتراكك هيتجدد» وبس.
String reminderBodyFor({
  required String label,
  required double amount,
  required DateTime dueAt,
}) =>
    '$label — ${formatMoney(amount, withCurrency: false)} ج.م يوم ${shortArabicDate(dueAt)}.';

const String kReminderTitle = 'اشتراك هيتجدد';

/// التذكيرات اللي المفروض تكون مجدولة دلوقتي.
///
/// بترجع تذكير لكل اشتراك مفعّل وقافل تذكيره مفتوح وله وقت في المستقبل،
/// وبس. اللي مش في القايمة دي المفروض يتلغي تنبيهه.
List<PlannedReminder> planReminders(
  Iterable<Map<String, dynamic>> subscriptions, {
  required DateTime now,
}) {
  final List<PlannedReminder> out = <PlannedReminder>[];
  for (final Map<String, dynamic> row in subscriptions) {
    if (!_enabled(row)) continue;
    if (!_reminderEnabled(row)) continue;
    final Object? idColumn = row['id'];
    if (idColumn is! num) continue;
    final DateTime? dueAt = DateTime.tryParse('${row['next_due_at'] ?? ''}');
    final DateTime? at = reminderTimeFor(
      dueAt: dueAt,
      daysBefore: reminderDaysOf(row),
      now: now,
    );
    if (at == null || dueAt == null) continue;
    final String label = '${row['label'] ?? ''}'.trim();
    out.add(
      PlannedReminder(
        subscriptionId: idColumn.toInt(),
        at: at,
        title: kReminderTitle,
        body: reminderBodyFor(
          label: label.isEmpty ? 'اشتراك' : label,
          amount: (row['amount'] as num?)?.toDouble() ?? 0,
          dueAt: dueAt,
        ),
      ),
    );
  }
  return out;
}
