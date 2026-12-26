// مفيش اسم شخص في واجهة التطبيق.
//
// كان في التحية اسم ثابت في الكود («مرحباً، فلان») والناس شافته في اللقطات.
// التحية بقت «مرحباً» بس، والاختبار ده بيمنع الاسم يرجع من أي باب: من نص
// التحية، ولا من نص جاهز في قائمة الاختبار اليدوي.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// الأسماء اللي مسموح تتأكد إنها مش موجودة. الاسم اللي كان في الكود، وأي اسم
/// شخص تاني يتحط هنا لو ظهر.
const List<String> kForbiddenNames = <String>['أحمد'];

void main() {
  test('no source file carries a personal name', () {
    final List<File> files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);
    for (final File file in files) {
      final String source = file.readAsStringSync();
      for (final String name in kForbiddenNames) {
        expect(
          source.contains(name),
          isFalse,
          reason:
              '${file.path} فيه اسم شخص («$name»). '
              'مفيش اسم في أي نص بيظهر للمستخدم.',
        );
      }
    }
  });

  test('every greeting string is just the greeting', () {
    // أي نص في الكود بيبدأ بـ«مرحباً» لازم يكون «مرحباً» لوحده: مفيش فاصلة
    // ولا اسم بعدها.
    final RegExp greeting = RegExp(r"'مرحباً[^']*'");
    final List<File> files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))
        .toList();
    for (final File file in files) {
      final String source = file.readAsStringSync();
      for (final RegExpMatch m in greeting.allMatches(source)) {
        expect(
          m.group(0),
          "'مرحباً'",
          reason: '${file.path}: التحية فيها زيادة «${m.group(0)}»',
        );
      }
    }
  });
}
