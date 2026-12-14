// سجل جهات التقسيط: كل جهة لها بلاطة وعلامة، والسجل مستقل عن سجل البنوك.
//
// اللقطة البصرية في test/instalment_evidence_test.dart (بتتكتب في /downloads).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalment_providers.dart';

void main() {
  test('every provider has a mark file in the bundle', () {
    // كل جهة لها بلاطة — مفيش جهة من غير علامة في المنتقي.
    for (final InstalmentProvider p in kInstalmentProviders) {
      expect(p.hasMark, isTrue, reason: p.nameEn);
      expect(p.mark, startsWith('assets/instalments/'));
      expect(p.mark, endsWith('-mark.png'));
      expect(File(p.mark).existsSync(), isTrue, reason: p.mark);
    }
  });

  test('banks and instalment providers never share a register', () {
    // جهة التقسيط بتتطابق من سجلها، ومفيش بنك اسمه زي جهة تقسيط.
    expect(instalmentProviderFor('فاليو')?.nameEn, 'valU');
    expect(instalmentProviderFor('CIB'), isNull);
  });
}
