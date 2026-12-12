// نسخة التطبيق وسجل التغييرات كمصدر واحد في الكود.
//
// مفيش `package_info_plus` في المشروع ومش هنضيف مكتبة عشان رقم: الأرقام دي
// بتتكتب هنا، و`test/app_info_test.dart` بيقارنها بـ`pubspec.yaml` وبـ
// `CHANGELOG.md` فمستحيل تفضل قديمة من غير ما الاختبار يمسكها.
class AppChange {
  const AppChange({
    required this.version,
    required this.date,
    required this.lines,
  });

  final String version;
  final String date;
  final List<String> lines;
}

/// نفس `version:` في pubspec.yaml (اللي قبل الـ +).
const String kAppVersion = '1.0.0';

/// نفس اللي بعد الـ + في pubspec.yaml.
const String kAppBuild = '1';

/// أحدث تغيير فوق، زي CHANGELOG.md بالظبط.
const List<AppChange> kAppChangelog = <AppChange>[
  AppChange(
    version: '1.0.0',
    date: '2026-12-10',
    lines: <String>[
      'اختبار إلزامي لـ1000 رسالة، وتأكيد قبل مسح البيانات، وملفات README وCHANGELOG.',
      'إصلاح تكرار الرسائل، ومطابقة الحساب البديلة، وأولوية تصنيف التحويلات، والتحقق من ملف النسخة الاحتياطية.',
    ],
  ),
];
