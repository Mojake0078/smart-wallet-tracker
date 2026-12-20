// حارس: أي هارنس لقطات لازم يرسم بثيم التطبيق (harnessTheme) مش بثيم يبنيه بإيده.
//
// السبب حقيقي وحصل: الثيم اتحوّل من cardColor لهيكس لـColorScheme، و14 هارنس
// كانوا بانين ThemeData بأنفسهم، فاللقطات فضلت شغالة لكن بقت صور لهارنس قديم
// مش للتطبيق — وواحد منها ادّى فرق 90% في لقطة الكلمات من غير أي تغيير حقيقي.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ملفات ليها سبب مشروع تبني ثيمها بنفسها.
const Map<String, String> allowed = <String, String>{
  'sheet_designs_capture_test.dart':
      'بترسم الشيت على خلفية محايدة مش خلفية التطبيق — تصميم مقصود',
  'subscriptions_capture_test.dart':
      'بتصوّر شكل Material 2 القديم (useMaterial3: false)',
  'reference_design_layout_test.dart':
      'رندر مرجعي للتصميم بمقاساته المقاسة، مش شاشة من التطبيق',
  'transaction_card_layout_test.dart':
      'كارت المعاملة المرجعي بمقاساته المقاسة، مش شاشة من التطبيق',
  'logo_evidence_test.dart': 'إثبات لوجوهات البنوك على خلفيات، مش شاشة',
};

void main() {
  test('capture harnesses render with the app theme', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity entity in Directory('test').listSync()) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final String name = entity.uri.pathSegments.last;
      if (allowed.containsKey(name) ||
          name == 'shot_helper.dart' ||
          name == 'harness_theme_guard_test.dart') {
        continue;
      }
      final String source = entity.readAsStringSync();
      if (source.contains('cardColor:')) {
        offenders.add('$name: بيبني لون كارت بإيده');
      }
      if (RegExp(r'(theme|darkTheme):\s*ThemeData\(').hasMatch(source)) {
        offenders.add('$name: بيبني ThemeData بدل harnessTheme');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'هارنسات اللقطات لازم تاخد الثيم من harnessTheme عشان '
          'اللقطة تفضل صورة للتطبيق:\n${offenders.join('\n')}',
    );
  });
}
