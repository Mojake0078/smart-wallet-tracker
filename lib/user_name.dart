// اسم صاحب التطبيق: التخزين، والتحية اللي بتعرضه، ونصوص الحوار.
//
// الاسم بيتخزن في جدول app_meta (مفتاح/قيمة) اللي التطبيق بيستخدمه أصلاً
// لإعدادات القفل وعلامة إذن الرسايل — مش عمود جديد ولا جدول جديد ولا اعتماد
// جديد، فالترقية من نسخة مثبّتة مش محتاجة ترقية قاعدة خالص: المفتاح بيبدأ
// مش موجود، وده معناه «مفيش اسم».
//
// التحية بتتبني وقت العرض من القيمة المخزّنة. مفيش اسم شخص ثابت في الكود،
// وtest/no_personal_name_test.dart لسه بيمنع واحد يرجع.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_lock.dart';

/// مفتاح الاسم في `app_meta`. القيمة نص حر: عربي أو إنجليزي.
const String kUserNameKey = 'user_name';

/// مفتاح «السؤال اتعرض مرة واحدة» في `app_meta`.
const String kUserNameAskedKey = 'user_name_asked';

/// أطول اسم بنقبله في الخانة.
const int kUserNameMaxLength = 40;

/// الاسم زي ما بيتخزن وبيتعرض: مسافات زيادة بتتشال، والنص الفاضي معناه
/// «مفيش اسم» — مش اسم فاضي بيتحفظ.
String normalizeUserName(String? raw) =>
    (raw ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// التحية في شريط الشاشة الرئيسية.
///
/// اسم فاضي (أو مسافات بس) بيرجّع التحية لوحدها — ده اللي بيحصل لما المستخدم
/// يتخطى السؤال أو يمسح الاسم من الإعدادات.
String homeGreeting(String? raw) {
  final String name = normalizeUserName(raw);
  if (name.isEmpty) return UserNameText.greetingOnly;
  // بتتبني من جزئين: التحية لوحدها، وبعدها الفاصلة والاسم. النص الجاهز في
  // المصدر فضل «مرحباً» لوحده زي ما اختبار الأسماء بيتوقع.
  return UserNameText.greetingOnly + UserNameText.greetingSeparator + name;
}

/// الاسم المحفوظ، أو نص فاضي لو مفيش. قاعدة مش قادرة تتقرأ مش سبب لمنع
/// التطبيق من الفتح: التحية بترجع «مرحباً» لوحدها.
Future<String> readUserName(LockKeyValueStore store) async {
  try {
    return normalizeUserName(await store.readMeta(kUserNameKey));
  } catch (error) {
    debugPrint('user name unreadable: $error');
    return '';
  }
}

/// بيحفظ الاسم بعد التطبيع. نص فاضي بيمسح الاسم بدل ما يحفظ سطر فاضي.
Future<void> writeUserName(LockKeyValueStore store, String raw) async {
  final String name = normalizeUserName(raw);
  if (name.isEmpty) {
    await clearUserName(store);
    return;
  }
  await store.writeMeta(kUserNameKey, name);
}

/// بيمسح الاسم: التحية بترجع «مرحباً» لوحدها.
Future<void> clearUserName(LockKeyValueStore store) =>
    store.writeMeta(kUserNameKey, '');

/// السؤال اتعرض قبل كده؟ لو القاعدة مش قادرة تتقرأ بنعتبر إنه اتعرض: حوار
/// على قراءة فاشلة أسوأ من مفيش حوار، والاسم بيتظبط من الإعدادات برضه.
Future<bool> userNameAsked(LockKeyValueStore store) async {
  try {
    return await store.readMeta(kUserNameAskedKey) == '1';
  } catch (error) {
    debugPrint('user name flag unreadable: $error');
    return true;
  }
}

/// العلامة بتتكتب بمجرد ما الحوار يتعرض، مش لما المستخدم يحفظ: اللي قال
/// «تخطي» قراره يتحفظ، ومش معنى إنه ساب الحوار إنه عايز يتسأل تاني.
Future<void> markUserNameAsked(LockKeyValueStore store) =>
    store.writeMeta(kUserNameAskedKey, '1');

/// نصوص الاسم. في مكان واحد عشان الاختبار يطابق اللي المستخدم بيقراه بالحرف،
/// ومحدش يعدّل واحد ويسيب التاني.
class UserNameText {
  UserNameText._();

  /// التحية الأساسية. اختبار `no_personal_name_test` بيتأكد إن كل نص في
  /// المصدر بيبدأ بـ«مرحباً» لسه هو التحية لوحدها.
  static const String greetingOnly = 'مرحباً';

  /// اللي بيتحط بين التحية والاسم.
  static const String greetingSeparator = '، ';

  static const String dialogTitleFirstRun = 'اسمك إيه؟';
  static const String dialogTitle = 'اسمك';
  static const String dialogBody =
      'بيظهر في التحية على الشاشة الرئيسية. '
      'بيتخزن على تليفونك بس، ومش بيتبعت لأي حد.';
  static const String fieldLabel = 'الاسم';
  static const String fieldHint = 'اكتب اسمك';
  static const String save = 'حفظ';
  static const String skip = 'تخطي';
  static const String clear = 'مسح الاسم';
  static const String cancel = 'إلغاء';
  static const String saveFailed = 'مقدرتش أحفظ الاسم. جرّب تاني.';

  static const String settingsTitle = 'اسمك';
  static const String settingsEmpty = 'مفيش اسم — التحية «مرحباً» بس';
}

/// حوار الاسم: الأول في أول فتح، ونفس الحوار من الإعدادات.
///
/// بيحمل الـcontroller بنفسه: الحوار بيفضل بيتبني وقت حركة الخروج بعد ما
/// `showDialog` ترجّع، فحامل برّي بيتقفل بدري بيوقع الشاشة.
class UserNameDialog extends StatefulWidget {
  const UserNameDialog({
    super.key,
    required this.initialName,
    required this.firstRun,
  });

  final String initialName;
  final bool firstRun;

  @override
  State<UserNameDialog> createState() => _UserNameDialogState();
}

class _UserNameDialogState extends State<UserNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pop(String? value) => Navigator.pop(context, value);

  @override
  Widget build(BuildContext context) {
    final bool hasName = widget.initialName.isNotEmpty;
    // الزر بلون الهوية، مش لون ماتيريال الافتراضي: نفس اللون اللي الشريط
    // والكارت الأخضر بيستخدموه، والنص عليه بيتقلب حسب سطوعه.
    final Color primary = Theme.of(context).primaryColor;
    final Color onPrimary =
        ThemeData.estimateBrightnessForColor(primary) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        key: const Key('user-name-dialog'),
        title: Text(
          widget.firstRun
              ? UserNameText.dialogTitleFirstRun
              : UserNameText.dialogTitle,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              UserNameText.dialogBody,
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('user-name-field'),
              controller: _controller,
              autofocus: widget.firstRun,
              maxLength: kUserNameMaxLength,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: UserNameText.fieldLabel,
                hintText: UserNameText.fieldHint,
              ),
              onSubmitted: _pop,
            ),
          ],
        ),
        actions: <Widget>[
          if (widget.firstRun)
            TextButton(
              key: const Key('user-name-skip'),
              onPressed: () => _pop(''),
              child: const Text(UserNameText.skip),
            )
          else ...<Widget>[
            if (hasName)
              TextButton(
                key: const Key('user-name-clear'),
                onPressed: () => _pop(''),
                child: const Text(UserNameText.clear),
              ),
            TextButton(
              key: const Key('user-name-cancel'),
              onPressed: () => _pop(null),
              child: const Text(UserNameText.cancel),
            ),
          ],
          FilledButton(
            key: const Key('user-name-save'),
            style: FilledButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: onPrimary,
            ),
            onPressed: () => _pop(_controller.text),
            child: const Text(UserNameText.save),
          ),
        ],
      ),
    );
  }
}
