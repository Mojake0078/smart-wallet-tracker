// البوابة الحية: الوركفلو اللي بيشتغل فعلًا، والملفات اللي بيقراها.
//
// التصحيح: `emulator.yml` و`emulator-macos.yml` مش البوابة — دول
// `workflow_dispatch` بس (تشخيص بإيد). اللي بيشتغل على push هو
// `emulator-ubuntu.yml`، وبينادي `bash tool/verify.sh --ci`، والبوابات كلها
// جوّه السكربت ده.
//
// الفتحة الحقيقية كانت في `push.branches`: `port/**` و`fix/*` (ما عدا فرع
// واحد) ماكانش ليهم رن على push. الاختبارات دي بتقفلها، وبتمنع الرجوع لأي
// شكل من أشكال «خطوة خضرا من غير فحص».
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// مهمة تحديث المراجع بترجّع نجاح عن قصد لما تحدّث المرجع. مش بوابة.
const Set<String> kMaintenanceOnly = <String>{'update-goldens.yml'};

String _code(String path) =>
    File(path)
        .readAsStringSync()
        .split('\n')
        .where((String line) => !line.trimLeft().startsWith('#'))
        .join('\n');

/// الفرع اللي بيشتغل على push فعلًا.
const String kLiveWorkflow = '.github/workflows/emulator-ubuntu.yml';

void main() {
  test('البوابة الحية بتشتغل على كل فروع الشغل', () {
    final String text = _code(kLiveWorkflow);
    final RegExpMatch? branches = RegExp(r'branches:\s*\[([^\]]*)\]')
        .firstMatch(text);
    expect(branches, isNotNull, reason: '$kLiveWorkflow: مفيش push.branches');
    final String list = branches!.group(1)!.replaceAll("'", '');

    for (final String required in <String>[
      'fix/**',
      'port/**',
      'work/**',
      'release/*',
      'main',
    ]) {
      expect(
        list,
        contains(required),
        reason:
            '$kLiveWorkflow: «$required» مش في push.branches — '
            'فرع زي ده مايتفحصش على push خالص',
      );
    }
  });

  test('البوابة الحية بتندي tool/verify.sh', () {
    expect(
      _code(kLiveWorkflow),
      contains('tool/verify.sh'),
      reason: 'البوابات كلها في السكربت؛ الوركفلو لازم ينديه',
    );
  });

  test('سكربت البوابات بيفشّل الرن لما خطوة تفشل', () {
    final String verify = _code('tool/verify.sh');
    expect(
      verify,
      contains('pipefail'),
      reason: 'بايب بدون pipefail بيبلع كود الخروج',
    );
    expect(
      verify,
      contains('exit 1'),
      reason: 'سكربت بيجمّع نتايج ومابيخرجش بكود فشل = بوابة بتكدب',
    );
  });

  test('flutter test في البوابة الحية مابيتحولش لبايب بيبلع الفشل', () {
    final String text = _code(kLiveWorkflow);
    for (final String line in text.split('\n')) {
      if (!line.contains('flutter test')) continue;
      expect(
        line,
        isNot(contains('| tail')),
        reason: '«${line.trim()}» — البايب بيرجّع كود tail مش كود الاختبار',
      );
    }
    expect(
      text,
      contains('pipefail'),
      reason: 'خطوات البوابة لازم تشتغل بـpipefail',
    );
  });

  test('مفيش continue-on-error في أي workflow بيشتغل على push', () {
    for (final FileSystemEntity entity in Directory(
      '.github/workflows',
    ).listSync()) {
      if (entity is! File) continue;
      final String path = entity.path;
      if (!path.endsWith('.yml') && !path.endsWith('.yaml')) continue;
      final String text = _code(path);
      final bool onPush =
          text.contains('\n  push:') ||
          text.contains('push:') && text.contains('branches:');
      if (!onPush) continue;
      expect(
        text,
        isNot(contains('continue-on-error')),
        reason: '$path: continue-on-error بيطلّع الرن أخضر والسويت واقعة',
      );
    }
  });

  test('مفيش بوابة بتبلع فشل drive أو test بـ|| true', () {
    final String script = _code('.github/scripts/emulator-steps.sh');
    for (final String line in script.split('\n')) {
      if (!line.contains('flutter drive') && !line.contains('flutter test')) {
        continue;
      }
      expect(
        line,
        isNot(contains('|| true')),
        reason: 'السكربت: «${line.trim()}» — الفشل بيتحوّل لنجاح',
      );
    }

    for (final FileSystemEntity entity in Directory(
      '.github/workflows',
    ).listSync()) {
      if (entity is! File) continue;
      final String path = entity.path;
      if (!path.endsWith('.yml')) continue;
      if (kMaintenanceOnly.contains(path.split('/').last)) continue;
      for (final String line in _code(path).split('\n')) {
        if (!line.contains('flutter test') && !line.contains('flutter drive')) {
          continue;
        }
        expect(
          line,
          isNot(contains('|| true')),
          reason: '$path: «${line.trim()}» — الفشل بيتحوّل لنجاح',
        );
      }
    }
  });
}
