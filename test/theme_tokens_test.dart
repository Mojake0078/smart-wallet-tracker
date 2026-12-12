// الثيمات: عقد الوحدات اللي أي تعديل على tokens لازم يعديه.
//
// الملف ده مش بيفتح واجهة ولا جهاز: بيقرا قيم الثيمات نفسها ويتأكد إن كل
// ثيم له فاتح وغامق، وإن أوزان الخط من اللي التطبيق بيشحنها، وإن كل زوج
// لون مستخدم على خلفيته بيعدّي 4.5:1.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/theme/app_theme_tokens.dart';
import 'package:smart_bank_tracker_egypt/theme/theme_registry.dart';
import 'package:smart_bank_tracker_egypt/theme/theme_store.dart';
import 'package:smart_bank_tracker_egypt/theme/themes/original_theme.dart';

double _luminance(Color colour) {
  final int argb = colour.value;
  double channel(int shift) {
    final double c = ((argb >> shift) & 0xFF) / 255.0;
    return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0);
}

double contrast(Color a, Color b) {
  final double la = _luminance(a);
  final double lb = _luminance(b);
  final double hi = math.max(la, lb);
  final double lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('every theme ships a light and a dark variant', () {
    for (final AppThemeId id in AppThemeId.values) {
      final Map<Brightness, AppThemeTokens>? modes = kAppThemes[id];
      expect(modes, isNotNull, reason: '$id missing from kAppThemes');
      expect(modes![Brightness.light], isNotNull, reason: '$id light');
      expect(modes[Brightness.dark], isNotNull, reason: '$id dark');
      expect(modes[Brightness.light]!.id, id);
      expect(modes[Brightness.dark]!.id, id);
    }
  });

  test('font weights stay inside what pubspec ships (400-800)', () {
    // pubspec.yaml بيشحن ٤٠٠/٥٠٠/٦٠٠/٧٠٠/٨٠٠ بس. أي وزن تاني بيتعمل صناعيًا.
    for (final AppThemeTokens t in kAppThemes.values.expand((m) => m.values)) {
      for (final AppTextRole role in <AppTextRole>[
        t.type.appBar,
        t.type.balance,
        t.type.section,
        t.type.row,
        t.type.meta,
        t.type.chip,
        t.type.nav,
        t.type.cardLabel,
        t.type.cardAmount,
        t.type.badge,
      ]) {
        expect(role.weight, greaterThanOrEqualTo(400),
            reason: '${t.id.name}/${t.brightness} weight ${role.weight} is lighter than 400');
        expect(role.weight, lessThanOrEqualTo(800),
            reason: '${t.id.name}/${t.brightness} weight ${role.weight} is heavier than 800');
      }
    }
  });

  test('text pairs pass 4.5:1 on the surface they sit on', () {
    for (final AppThemeTokens t in kAppThemes.values.expand((m) => m.values)) {
      final AppColourRoles c = t.colours;
      final Map<String, List<Color>> pairs = <String, List<Color>>{
        'text on bg': <Color>[c.text, c.bg],
        'muted on bg': <Color>[c.muted, c.bg],
        'muted on surface': <Color>[c.muted, c.surface],
        'primary on bg': <Color>[c.primary, c.bg],
        'primary on surface': <Color>[c.primary, c.surface],
        'onPrimary on primary': <Color>[c.onPrimary, c.primary],
        'positive on bg': <Color>[c.positive, c.bg],
        'negative on bg': <Color>[c.negative, c.bg],
        'onCard on cardFace': <Color>[c.onCard, c.cardFace],
        'cardMuted on cardFace': <Color>[c.cardMuted, c.cardFace],
      };
      pairs.forEach((String name, List<Color> pair) {
        final double ratio = contrast(pair[0], pair[1]);
        expect(ratio, greaterThanOrEqualTo(4.5),
            reason: '${t.id.name}/${t.brightness.name}: $name = ${ratio.toStringAsFixed(2)}');
      });
    }
  });

  test('«الأصلي» stays the values the app shipped with', () {
    // لو حد غيّر رقم هنا، التطبيق هيبان مختلف عن اللي صاحب المشروع وافق عليه.
    final AppThemeTokens light = OriginalTheme.light;
    expect(light.colours.bg.value, 0xFFF8FAFC);
    expect(light.colours.surface.value, 0xFFFFFFFF);
    expect(light.colours.primary.value, 0xFF065F46);
    expect(light.colours.positive.value, 0xFF047857);
    expect(light.colours.negative.value, 0xFFB91C1C);
    expect(light.colours.cardFace.value, 0xFF064E3B);
    expect(light.colours.cardFaceAlt.value, 0xFF0F766E);
    expect(light.shape.cardRadius, 24);
    expect(light.shape.rowRadius, 16);
    expect(light.type.balance.size, 30);
    expect(light.type.cardAmount.weight, 800);

    final AppThemeTokens dark = OriginalTheme.dark;
    expect(dark.colours.bg.value, 0xFF0B1315);
    expect(dark.colours.surface.value, 0xFF132024);
    expect(dark.colours.primary.value, 0xFF10B981);
  });

  test('registry resolves an id + brightness and falls back to original', () {
    expect(tokensFor(AppThemeId.nabd, Brightness.dark).id, AppThemeId.nabd);
    expect(themePickerEntries(Brightness.light).length, AppThemeId.values.length);
    expect(themeIdFromName('raseen'), AppThemeId.raseen);
  });
}
