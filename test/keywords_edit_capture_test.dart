// لقطات شاشة الإضافة والشيل في قايمة الكلمات: الورقة اللي بيضيف بيها،
// والتأكيد اللي بيقول الكلمة دي قبلت كام رسالة.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/keywords.dart';
import 'package:smart_bank_tracker_egypt/keywords_page.dart';

import 'shot_helper.dart';

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

ThemeData _theme(Brightness brightness) => ThemeData(
      fontFamily: 'Alexandria',
      brightness: brightness,
      scaffoldBackgroundColor:
          brightness == Brightness.dark ? const Color(0xFF0B1315) : const Color(0xFFF8FAFC),
      cardColor: brightness == Brightness.dark ? const Color(0xFF132024) : Colors.white,
      primaryColor:
          brightness == Brightness.dark ? const Color(0xFF10B981) : const Color(0xFF065F46),
    ).copyWith(
      textTheme: ThemeData(brightness: brightness)
          .textTheme
          .apply(fontFamily: 'Alexandria', fontFamilyFallback: <String>['Roboto']),
    );

List<KeywordEntry> _entries() => <KeywordEntry>[
      const KeywordEntry(
        id: 1,
        word: 'كشف',
        meaning: KeywordMeaning.expense,
        accountId: 1,
        accountLabel: 'CIB • 6520',
      ),
      ...seedKeywordEntries(),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      theme: _theme(Brightness.dark),
      home: KeywordsPage(
        load: () async => _entries(),
        canEdit: true,
        onAdd: (String w, KeywordMeaning m, int? a) async =>
            KeywordEntry(word: w, meaning: m, accountId: a),
        onRemove: (int id) async {},
        acceptedCount: (String word) async => 14,
        loadAccounts: () async => <Map<String, dynamic>>[
          <String, dynamic>{'id': 1, 'bank_name': 'CIB', 'last4': '6520'},
          <String, dynamic>{'id': 2, 'bank_name': 'NBE', 'last4': '4512'},
        ],
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('ورقة إضافة كلمة', (WidgetTester tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const Key('keywords-add')));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/keywords-add-dark.png');
  });

  testWidgets('تأكيد شيل كلمة', (WidgetTester tester) async {
    await pumpPage(tester);
    await tester.scrollUntilVisible(
        find.byKey(const Key('keyword-remove-كشف')), 300);
    await tester.tap(find.byKey(const Key('keyword-remove-كشف')));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/keywords-remove-dark.png');
  });
}
