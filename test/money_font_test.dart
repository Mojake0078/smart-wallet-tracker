// خط المبالغ: خط التطبيق (IBM Plex Sans Arabic)، وأرقام بعرض واحد.
//
// الشكل اللي الفلوس بتتكتب بيه مش تفصيلة: العمود اللي أرقامه بتتغيّر عرض
// بيتزحلق مع كل تحديث، والمبلغ اللي بيتقري غلط أغلى من أي لون.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';

void main() {
  test('moneyStyle بيحافظ على اللي جاله وبيضيف الخط والأرقام الثابتة', () {
    const TextStyle base = TextStyle(fontSize: 30, fontWeight: FontWeight.w800);
    final TextStyle style = moneyStyle(base);
    expect(style.fontFamily, AppTheme.fontFamily);
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(style.fontSize, 30);
    expect(style.fontWeight, FontWeight.w800);
  });

  test('moneyStyle من غير نمط برضه بياخد الخط والأرقام', () {
    final TextStyle style = moneyStyle();
    expect(style.fontFamily, kMoneyFontFamily);
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
  });

  testWidgets('MoneyText بيرسم المبلغ بالنمط ده', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MoneyText('44,209.00 ج.م')),
    );
    final Text text = tester.widget<Text>(find.byType(Text));
    expect(text.data, '44,209.00 ج.م');
    expect(text.style?.fontFamily, AppTheme.fontFamily);
    expect(
      text.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  test('العائلة معرّفة في pubspec بخمس أوزان وملفاتها موجودة', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: ${AppTheme.fontFamily}'));
    for (final String weight in <String>['400', '500', '600', '700']) {
      expect(
        pubspec,
        contains('weight: $weight'),
        reason: 'وزن $weight مش في pubspec',
      );
    }
    for (final String name in <String>[
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
    ]) {
      final File font = File('assets/fonts/plex/IBMPlexSansArabic-$name.ttf');
      expect(font.existsSync(), isTrue, reason: 'ملف $name مش موجود');
      expect(
        font.lengthSync(),
        greaterThan(100000),
        reason: '$name مش خط كامل',
      );
    }
  });
}
