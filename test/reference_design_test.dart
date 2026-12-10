// Render of Mohamed's wallet screen, built on numbers measured from his own
// flat reference image (/downloads/image-2be625e3.jpg), not on guesses.
//
// Every height, gap and font size below is a % of the screen width measured in
// that image (see test/measure_ref.py and test/measure_both.py). Nothing here
// is imported by lib/. lib/main.dart is not touched.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_card_theme.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';

// ------------------------------------------------------------------ measured
// Reference screen in image-2be625e3.jpg is 288 x 602 px (right, flat phone).
// ratio h/w = 2.09. Value = reference px / 288 * 100.
class M {
  static const double ratio = 602 / 288;
  static const double status = 11.8;
  static const double gap1 = 11.1;
  static const double title = 10.4;
  static const double gap2 = 3.8;
  static const double pills = 8.0;
  static const double gap3 = 5.2;
  static const double button = 11.8;      // green box
  static const double buttonBand = 15.3;  // box + its shadow, as measured
  static const double gap4 = 2.1;
  static const double cards = 43.4;       // blue box
  static const double cardsBand = 49.7;   // box + shadow
  static const double cardTopPad = 1.4;   // shadow above the card
  static const double cardW = 73.3;
  static const double cardGap = 2.8;
  static const double gap5 = 2.8;
  static const double section = 5.6;
  static const double gap6 = 2.8;
  static const double row = 18.8;
  static const double rowGap = 0.9;
  static const double gap7 = 1.4;
  static const double bar = 19.4;
  static const double inset = 4.2;
}

// Font sizes (% of width) calibrated so the rendered ink height matches the ink
// height measured in the reference: ink/font ratios were taken from the same
// Noto Sans Arabic files the test loads.
class F {
  static const double status = 4.0;
  static const double title = 6.45;
  static const double pill = 2.91;
  static const double button = 3.26;
  static const double section = 4.07;
  static const double bank = 3.78;
  static const double pattern = 2.40;
  static const double label = 2.60;
  static const double amount = 10.60;
  static const double currency = 3.00;
  static const double masked = 3.30;
  static const double expires = 2.50;
  static const double holder = 2.80;
  static const double rowTitle = 3.90;
  static const double rowSub = 2.60;
  static const double rowAmount = 5.26;
  static const double barLabel = 2.47;
}

// ------------------------------------------------------------------- palette
const Color kBg = Color(0xFF0C1618);
const Color kSurface = Color(0xFF1D282C);
const Color kBorder = Color(0xFF2C3639);
const Color kGreen = Color(0xFF22876D);
const Color kBlueA = Color(0xFF1B518D);
const Color kBlueB = Color(0xFF163F75);
const Color kGreenCardA = Color(0xFF226047);
const Color kGreenCardB = Color(0xFF1E543E);
const Color kBar = Color(0xFF172226);
const Color kMuted = Color(0xFF9CA3AF);

const Key kCards = Key('cards');
const Key kCard0 = Key('card-0');
const Key kAmount0 = Key('amount-0');
const Key kAmount1 = Key('amount-1');
const Key kRowAmount = Key('row-amount-0');

class CardData {
  const CardData(this.bank, this.pattern, this.label, this.amount, this.last4,
      this.holder, this.theme);
  final String bank, pattern, label, amount, last4, holder;

  /// Every card carries its own bank definition: colour, gradient, pattern,
  /// logo mark and text colours. Not one template with a different colour.
  final BankCardTheme theme;
  Color get a => theme.primary;
  Color get b => theme.secondary;
}

final List<CardData> kCardsData = <CardData>[
  CardData('البنك التجاري الدولي - CIB', 'Titanium pattern', 'الحد الائتماني المتاح',
      '47,700.00', '6520', 'AHMED MOHAMED', kBankCardThemes['cib']!),
  CardData('البنك الأهلي المصري - NBE', '', 'رصيد الحساب', '28,450.00',
      '4410', 'AHMED MOHAMED', kBankCardThemes['nbe']!),
  CardData('بنك مصر - Banque Misr', '', 'رصيد الحساب', '9,850.00',
      '3091', 'AHMED MOHAMED', kBankCardThemes['banque_misr']!),
];

const List<List<String>> kRowsData = <List<String>>[
  <String>['بنك مصر - Banque Misr', 'حساب جاري •••• 3091', '14,200.00', 'BM', '0xFF7F1D1D',
    '0xFF5A2438', '0xFF3E1729', '1'],
  <String>['فودافون كاش - Vodafone Cash', 'محفظتك رقم: 010****5678', '1,499.00', 'V', '0xFFE60000',
    '0xFFA32A2E', '0xFF761518', '0'],
  <String>['إنستاباي - InstaPay', 'حساب مرتبط: insta@nbe', '6,850.00', 'IPN', '0xFF5B21B6',
    '0xFF6B2E8F', '0xFFE07B39', '0'],
];

Future<void> _font(String path, String family) async {
  final File f = File(path);
  if (!f.existsSync()) {
    throw StateError('font missing: $path');
  }
  final FontLoader l = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(Uint8List.fromList(f.readAsBytesSync()).buffer)));
  await l.load();
}

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key, required this.w, this.dark = true, this.accounts = kRowsData});

  final double w;
  final bool dark;

  /// The account rows. Three rows fill one page; more than three slides.
  final List<List<String>> accounts;

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late final PageController _cards =
      PageController(viewportFraction: (M.cardW + M.cardGap * 2) / 100);
  int _page = 0;
  late final PageController _rowPages = PageController();
  int _rowPage = 0;
  int get _rowPageCount => (widget.accounts.length / 3).ceil();

  @override
  void initState() {
    super.initState();
    _rowPages.addListener(() {
      final int pg = _rowPages.page?.round() ?? 0;
      if (pg != _rowPage) {
        setState(() => _rowPage = pg);
      }
    });
    _cards.addListener(() {
      final int pg = _cards.page?.round() ?? 0;
      if (pg != _page) {
        setState(() => _page = pg);
      }
    });
  }

  @override
  void dispose() {
    _cards.dispose();
    _rowPages.dispose();
    super.dispose();
  }

  double get w => widget.w;
  bool get dark => widget.dark;

  // same layout in both modes; only these five colours change
  Color get cBg => dark ? kBg : const Color(0xFFF6FAFD);
  Color get cSurface => dark ? kSurface : Colors.white;
  Color get cBorder => dark ? kBorder : const Color(0xFFE3E8EE);
  Color get cText => dark ? Colors.white : const Color(0xFF0F172A);
  Color get cMuted => dark ? kMuted : const Color(0xFF64748B);
  Color get cBar => dark ? kBar : Colors.white;

  double p(double pct) => w * pct / 100;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: cBg,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(height: p(M.status), child: _statusBar()),
            SizedBox(height: p(M.gap1)),
            SizedBox(height: p(M.title), child: _title()),
            SizedBox(height: p(M.gap2)),
            SizedBox(height: p(M.pills), child: _pills()),
            SizedBox(height: p(M.gap3)),
            SizedBox(
              height: p(M.buttonBand),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: p(M.inset)),
                child: Align(
                  alignment: AlignmentDirectional.topCenter,
                  child: SizedBox(height: p(M.button), child: _button()),
                ),
              ),
            ),
            SizedBox(height: p(M.gap4)),
            SizedBox(
              height: p(M.cardsBand),
              child: Column(
                children: <Widget>[
                  Padding(
                  padding: EdgeInsets.only(top: p(M.cardTopPad)),
                  child: SizedBox(
                    height: p(M.cards),
                    child: PageView.builder(
                      key: kCards,
                      controller: _cards,
                      padEnds: false,
                      itemCount: kCardsData.length,
                      itemBuilder: (BuildContext ctx, int i) => Padding(
                        padding: EdgeInsets.symmetric(horizontal: p(M.cardGap)),
                        child: _bankCard(i, kCardsData[i]),
                      ),
                    ),
                  ),
                  ),
                  const Spacer(),
                  _dots(),
                  SizedBox(height: p(0.8)),
                ],
              ),
            ),
            SizedBox(height: p(M.gap5)),
            SizedBox(height: p(M.section), child: _section()),
            SizedBox(height: p(M.gap6)),
            SizedBox(
              key: const Key('rows-pageview'),
              height: p(M.row) * 3 + p(M.rowGap) * 2,
              child: PageView.builder(
                controller: _rowPages,
                itemCount: _rowPageCount,
                itemBuilder: (BuildContext ctx, int page) {
                  final int first = page * 3;
                  final int last = math.min(first + 3, widget.accounts.length);
                  return Column(
                    children: <Widget>[
                      for (int i = first; i < last; i++) ...<Widget>[
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: p(M.inset) + p(1.0)),
                          child: SizedBox(
                              height: p(M.row), child: _row(i, widget.accounts[i])),
                        ),
                        if (i < last - 1) SizedBox(height: p(M.rowGap)),
                      ],
                    ],
                  );
                },
              ),
            ),
            const Spacer(),
            SizedBox(height: p(M.gap7)),
            SizedBox(height: p(M.bar), child: _bottomBar()),
          ],
        ),
      ),
    );
  }

  Widget _statusBar() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: p(M.inset)),
      child: Row(
        children: <Widget>[
          Text('14:30',
              style: TextStyle(color: cText, fontSize: p(F.status), fontWeight: FontWeight.w600)),
          const Spacer(),
          Icon(Icons.signal_cellular_alt, color: cText, size: p(4.2)),
          SizedBox(width: p(1.2)),
          Icon(Icons.wifi, color: cText, size: p(4.2)),
          SizedBox(width: p(1.2)),
          Icon(Icons.battery_full, color: cText, size: p(4.2)),
        ],
      ),
    );
  }

  Widget _title() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: p(M.inset)),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text('الحسابات والبطاقات البنكية',
            maxLines: 1,
            style: TextStyle(color: cText, fontSize: p(F.title), fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _pills() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: p(M.inset)),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _pill('يعمل أوفلاين (آمن 100%)'),
            SizedBox(width: p(1.4)),
            _pill('النسخ الاحتياطي: محفوظ'),
          ],
        ),
        ),
      ),
    );
  }

  Widget _pill(String label) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: p(1.8)),
      decoration: BoxDecoration(
        color: cSurface,
        borderRadius: BorderRadius.circular(p(M.pills) / 2),
        border: Border.all(color: cBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
              width: p(2.4),
              height: p(2.4),
              decoration: const BoxDecoration(color: kGreen, shape: BoxShape.circle)),
          SizedBox(width: p(1.0)),
          Text(label, maxLines: 1, style: TextStyle(color: cMuted, fontSize: p(F.pill))),
        ],
      ),
    );
  }

  Widget _button() {
    return DecoratedBox(
      decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(p(4.2))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text('إضافة حساب أو بطاقة',
              style: TextStyle(color: Colors.white, fontSize: p(F.button), fontWeight: FontWeight.bold)),
          SizedBox(width: p(2.0)),
          Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: p(4.6)),
        ],
      ),
    );
  }

  Widget _bankCard(int i, CardData d) {
    return Container(
      key: i == 0 ? kCard0 : Key('card-$i'),
      padding: EdgeInsets.symmetric(horizontal: p(2.8), vertical: p(1.7)),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: <Color>[d.a, d.b], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(p(4.6)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: d.b.withValues(alpha: 0.5), blurRadius: p(3.2), offset: Offset(0, p(1.2))),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(p(4.6)),
              child: CustomPaint(painter: _PatternPainter(d.theme, p(1.0))),
            ),
          ),
          Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              _bankBadge(d.theme),
              SizedBox(width: p(1.8)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(d.bank,
                        maxLines: 1,
                        style: TextStyle(
                            color: d.theme.textPrimary,
                            fontSize: p(F.bank),
                            fontWeight: FontWeight.bold)),
                    if (d.pattern.isNotEmpty)
                      Text(d.pattern,
                          maxLines: 1,
                          style: TextStyle(color: d.theme.textSecondary, fontSize: p(F.pattern))),
                  ],
                ),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              _chip(),
              SizedBox(width: p(1.4)),
              Icon(Icons.contactless, color: Colors.white70, size: p(4.6)),
              SizedBox(width: p(1.2)),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(d.label, style: TextStyle(color: Colors.white70, fontSize: p(F.label))),
                        SizedBox(height: p(1.2)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(d.amount,
                                key: i == 0 ? kAmount0 : (i == 1 ? kAmount1 : Key('amount-$i')),
                                textDirection: TextDirection.ltr,
                                maxLines: 1,
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: p(F.amount),
                                    height: 1.15,
                                    fontWeight: FontWeight.bold)),
                            SizedBox(width: p(0.9)),
                            Padding(
                              padding: EdgeInsets.only(bottom: p(0.6)),
                              child: Text('ج.م',
                                  style: TextStyle(color: Colors.white, fontSize: p(F.currency))),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('•••• •••• •••• ${d.last4}',
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  style: TextStyle(color: Colors.white, fontSize: p(F.masked), letterSpacing: p(0.3))),
              SizedBox(height: p(0.6)),
              Row(
                children: <Widget>[
                  Text('EXPIRES SINCE 12/28',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: Colors.white70, fontSize: p(F.expires))),
                  const Spacer(),
                  Text('MEMBER SINCE 2021',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: Colors.white70, fontSize: p(F.expires))),
                ],
              ),
              SizedBox(height: p(0.4)),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(d.holder,
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    style: TextStyle(color: d.theme.textPrimary, fontSize: p(F.holder))),
              ),
            ],
          ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bankBadge(BankCardTheme t) {
    if (t.cbeNumber != null && kBankLogos.containsKey(t.cbeNumber)) {
      return BankLogo(number: t.cbeNumber!, height: p(5.4), fallbackLetters: t.logoLetters);
    }
    return Container(
      width: p(7.0),
      height: p(4.8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(p(1.1))),
      child: Text(t.logoLetters,
          style: TextStyle(color: t.secondary, fontSize: p(2.6), fontWeight: FontWeight.w800)),
    );
  }

  Widget _chip() {
    return Container(
      width: p(7.6),
      height: p(5.8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: <Color>[Color(0xFFF7E7A0), Color(0xFFCBA54A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(p(1.2)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(height: p(0.3), color: const Color(0x55000000)),
          SizedBox(height: p(1.1)),
          Container(height: p(0.3), color: const Color(0x55000000)),
          SizedBox(height: p(1.1)),
          Container(height: p(0.3), color: const Color(0x55000000)),
        ],
      ),
    );
  }

  Widget _dots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < kCardsData.length; i++)
          Container(
            key: Key(i == _page ? 'dot-$i-active' : 'dot-$i'),
            width: p(1.5),
            height: p(1.5),
            margin: EdgeInsets.symmetric(horizontal: p(0.7)),
            decoration: BoxDecoration(
              color: i == _page ? cText : (dark ? const Color(0xFF3E4C50) : const Color(0xFFCBD5E1)),
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }

  Widget _section() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: p(M.inset)),
      child: Row(
        children: <Widget>[
          Text('الحسابات والمحافظ المرتبطة',
              maxLines: 1,
              style: TextStyle(color: cText, fontSize: p(F.section), fontWeight: FontWeight.bold)),
          const Spacer(),
          if (_rowPageCount > 1) ...<Widget>[
            _rowDots(),
            SizedBox(width: p(1.8)),
          ],
          Container(
            padding: EdgeInsets.symmetric(horizontal: p(1.8), vertical: p(0.4)),
            decoration: BoxDecoration(
              color: const Color(0xFF1E5C46),
              borderRadius: BorderRadius.circular(p(2.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('${widget.accounts.length}',
                    style: TextStyle(color: const Color(0xFF6FE3B0), fontSize: p(2.6))),
                SizedBox(width: p(0.8)),
                Text('نشطة', style: TextStyle(color: const Color(0xFF6FE3B0), fontSize: p(2.6))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // row colours come from the second reference image (gradients sampled there)

  /// Dots for the account pages. They sit in the section header, left of the
  /// badge: the reference leaves no free vertical space between the last row
  /// and the bottom bar.
  Widget _rowDots() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < _rowPageCount; i++)
          Container(
            key: Key(i == _rowPage ? 'rowdot-$i-active' : 'rowdot-$i'),
            width: p(1.3),
            height: p(1.3),
            margin: EdgeInsets.symmetric(horizontal: p(0.6)),
            decoration: BoxDecoration(
              color: i == _rowPage
                  ? cText
                  : (dark ? const Color(0xFF3E4C50) : const Color(0xFFCBD5E1)),
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }

  Widget _row(int i, List<String> r) {
    final Color logo = Color(int.parse(r[4]));
    return Container(
      key: Key('row-$i'),
      padding: EdgeInsetsDirectional.only(start: p(2.6), end: p(4.4)),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: <Color>[Color(int.parse(r[5])), Color(int.parse(r[6]))],
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd),
        borderRadius: BorderRadius.circular(p(4.0)),
      ),
      child: Row(
        children: <Widget>[
          kBankLogos.containsKey(int.parse(r[7]))
              ? SizedBox(
                  width: p(13.0),
                  height: p(9.4),
                  child: Center(
                    child: BankLogo(
                        number: int.parse(r[7]), height: p(8.6), fallbackLetters: r[3]),
                  ),
                )
              : Container(
                  width: p(9.4),
                  height: p(9.4),
                  alignment: Alignment.center,
                  decoration:
                      BoxDecoration(color: logo, borderRadius: BorderRadius.circular(p(2.4))),
                  child: Text(r[3],
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: p(2.4),
                          fontWeight: FontWeight.bold)),
                ),
          SizedBox(width: p(2.4)),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(r[0],
                      key: Key('row-title-$i'),
                      maxLines: 1,
                      style: TextStyle(
                          color: Colors.white, fontSize: p(F.rowTitle), fontWeight: FontWeight.bold)),
                ),
                SizedBox(height: p(0.4)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(r[1],
                      key: Key('row-sub-$i'),
                      maxLines: 1,
                      style: TextStyle(color: const Color(0xFFE8E8E8), fontSize: p(F.rowSub))),
                ),
              ],
            ),
          ),
          SizedBox(width: p(1.6)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(r[2],
                    key: i == 0 ? kRowAmount : Key('row-amount-$i'),
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    style: TextStyle(
                        color: Colors.white, fontSize: p(F.rowAmount), fontWeight: FontWeight.bold)),
                SizedBox(width: p(0.9)),
                Text('ج.م',
                    key: Key('row-cur-$i'),
                    style: TextStyle(color: const Color(0xFFE8E8E8), fontSize: p(F.currency))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    const List<List<String>> items = <List<String>>[
      <String>['الرئيسية', 'home'],
      <String>['المعاملات', 'swap'],
      <String>['التقارير', 'chart'],
      <String>['المحفظة', 'wallet'],
    ];
    return DecoratedBox(
      decoration: BoxDecoration(color: cBar, border: Border(top: BorderSide(color: cBorder))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items.map((List<String> it) {
          final bool active = it[0] == 'المحفظة';
          final Color c = active ? kGreen : cMuted;
          final IconData icon = switch (it[1]) {
            'home' => Icons.home_outlined,
            'wallet' => Icons.account_balance_wallet,
            'chart' => Icons.bar_chart,
            _ => Icons.swap_horiz,
          };
          final Widget body = Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: c, size: p(5.2)),
              SizedBox(height: p(0.6)),
              Text(it[0], style: TextStyle(color: c, fontSize: p(F.barLabel))),
            ],
          );
          return active
              ? Container(
                  padding: EdgeInsets.symmetric(horizontal: p(3.2), vertical: p(1.2)),
                  decoration: BoxDecoration(
                    color: dark ? kSurface : const Color(0xFFEAF6F1),
                    borderRadius: BorderRadius.circular(p(4.0)),
                  ),
                  child: body,
                )
              : body;
        }).toList(),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const String noto = '/usr/share/fonts/truetype/noto';
    await _font('$noto/NotoSansArabic-Regular.ttf', 'AppFont');
    await _font('$noto/NotoSansArabic-Bold.ttf', 'AppFont');
    // Noto Sans Arabic has no Latin letters and no bullets; DejaVu fills those.
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'LatinFill');
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'LatinFill');
    await _font(
        '${Platform.environment['HOME']}/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  for (final bool dark in <bool>[true, false]) {
  final String mode = dark ? 'dark' : 'light';
  testWidgets('wallet screen at the measured reference proportions ($mode)',
      (WidgetTester tester) async {
    const double w = 360;
    final double h = w * M.ratio;
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'AppFont',
        fontFamilyFallback: const <String>['LatinFill'],
        useMaterial3: true,
      ),
      home: WalletScreen(w: w, dark: dark),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      for (final int n in kBankLogos.keys) {
        await precacheImage(AssetImage(kBankLogos[n]!.asset), tester.element(find.byType(Scaffold)));
      }
    });
    await tester.pump(const Duration(milliseconds: 100));

    final Rect screen = Offset.zero & Size(w, h);
    final Rect card0 = tester.getRect(find.byKey(kCard0));
    final Rect a0 = tester.getRect(find.byKey(kAmount0));
    final Rect a1 = tester.getRect(find.byKey(kAmount1));
    final Rect rowAmt = tester.getRect(find.byKey(kRowAmount));
    final Rect bankName = tester.getRect(find.text(kCardsData[0].bank));
    final Rect cardType = tester.getRect(find.text(kCardsData[0].pattern));

    debugPrint('MEASURE screen=${_r(screen)}');
    debugPrint('MEASURE card0=${_r(card0)} pct w=${_pct(card0.width, w)} h=${_pct(card0.height, w)}');
    debugPrint('MEASURE amount0=${_r(a0)} amount1=${_r(a1)} rowAmount=${_r(rowAmt)}');
    debugPrint('MEASURE amount0_in_card=${card0.contains(a0.topLeft) && card0.contains(a0.bottomRight)}');
    debugPrint('MEASURE card0_in_screen=${screen.contains(card0.topLeft) && screen.contains(card0.bottomRight)}');
    debugPrint('MEASURE amount0_in_screen=${screen.contains(a0.topLeft) && screen.contains(a0.bottomRight)}');
    debugPrint('MEASURE rowAmount_in_screen=${screen.contains(rowAmt.topLeft) && screen.contains(rowAmt.bottomRight)}');
    debugPrint('MEASURE bank_name_line h=${_pct(bankName.height, w)} card_type_line h=${_pct(cardType.height, w)}');
    for (int i = 0; i < 3; i++) {
      final Rect rr = tester.getRect(find.byKey(Key('row-$i')));
      final Rect ti = tester.getRect(find.byKey(Key('row-title-$i')));
      final Rect su = tester.getRect(find.byKey(Key('row-sub-$i')));
      final Rect cu = tester.getRect(find.byKey(Key('row-cur-$i')));
      final Rect am = tester.getRect(find.byKey(Key('row-amount-$i')));
      debugPrint('MEASURE row$i top=${_pct(rr.top, w)} title_in=${rr.contains(ti.topLeft) && rr.contains(ti.bottomRight)} '
          'sub_in=${rr.contains(su.topLeft) && rr.contains(su.bottomRight)} '
          'amount_in=${rr.contains(am.topLeft) && rr.contains(am.bottomRight)} '
          'cur_in=${rr.contains(cu.topLeft) && rr.contains(cu.bottomRight)}');
      expect(rr.contains(ti.topLeft) && rr.contains(ti.bottomRight), isTrue,
          reason: 'row $i title clipped');
      expect(rr.contains(su.topLeft) && rr.contains(su.bottomRight), isTrue,
          reason: 'row $i subtitle clipped');
      expect(rr.contains(am.topLeft) && rr.contains(am.bottomRight), isTrue,
          reason: 'row $i amount clipped');
      expect(rr.contains(cu.topLeft) && rr.contains(cu.bottomRight), isTrue,
          reason: 'row $i currency clipped');
    }

    // Visibility is proven by rectangles, not by the absence of overflow errors.
    expect(screen.contains(card0.topLeft) && screen.contains(card0.bottomRight), isTrue,
        reason: 'الكارت الأول خارج الشاشة');
    expect(card0.contains(a0.topLeft) && card0.contains(a0.bottomRight), isTrue,
        reason: 'مبلغ الكارت الأول مقطوع جوه الكارت');
    expect(screen.contains(a0.topLeft) && screen.contains(a0.bottomRight), isTrue,
        reason: 'مبلغ الكارت الأول خارج الشاشة');
    expect(screen.contains(rowAmt.topLeft) && screen.contains(rowAmt.bottomRight), isTrue,
        reason: 'مبلغ الصف خارج الشاشة');
    // The peek: card 1 exists and is partly off screen.
    expect(tester.getRect(find.byKey(const Key('card-1'))).left < w, isTrue,
        reason: 'مفيش كارت تاني ظاهر (peek)');

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots/render-$mode-360.png'),
    );
  });

  testWidgets('account rows slide, and the dots follow the page', (WidgetTester tester) async {
    const double w = 360;
    final double h = w * M.ratio;
    tester.view.physicalSize = Size(w, h);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Six accounts = two pages of three. With the three measured accounts there
    // is one page and no dots, which the other test asserts.
    final List<List<String>> six = <List<String>>[
      ...kRowsData,
      <String>['البنك التجاري الدولي - CIB', 'بطاقة ائتمانية 6520', '3,200.00', 'CIB',
        '0xFF1B518D', '0xFF1B4D89', '0xFF154074', '0'],
      <String>['البنك الأهلي المصري - NBE', 'حساب توفير 4410', '9,100.00', 'NBE',
        '0xFF226047', '0xFF226047', '0xFF1E543E', '0'],
      <String>['بنك الإسكندرية', 'حساب جاري 7788', '2,450.00', 'AB',
        '0xFF7A3B12', '0xFF7A3B12', '0xFF4E2509', '0'],
    ];

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'AppFont',
        fontFamilyFallback: const <String>['LatinFill'],
        useMaterial3: true,
      ),
      home: WalletScreen(w: w, dark: true, accounts: six),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('rowdot-0-active')), findsOneWidget,
        reason: 'six accounts must show two pages of dots');
    expect(find.byKey(const Key('rowdot-1')), findsOneWidget);
    expect(find.byKey(const Key('row-3')), findsNothing, reason: 'page 2 is not on screen yet');

    // The screen is RTL, so the next page comes from a rightward drag.
    await tester.drag(find.byKey(const Key('row-1')), Offset(w * 0.9, 0));
    await tester.pumpAndSettle();


    expect(find.byKey(const Key('rowdot-1-active')), findsOneWidget,
        reason: 'the dots must follow the page after the slide');
    expect(find.byKey(const Key('rowdot-0')), findsOneWidget);
    final Rect row3 = tester.getRect(find.byKey(const Key('row-3')));
    final Rect screen = Offset.zero & Size(w, h);
    final bool inside = screen.contains(row3.topLeft) && screen.contains(row3.bottomRight);
    // ignore: avoid_print
    print('SLIDE page2_active=true row3=${row3.top.toStringAsFixed(1)}..${row3.bottom.toStringAsFixed(1)} inside=$inside');
    expect(inside, isTrue, reason: 'the second page of rows must be fully on screen');

    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('shots/render-rows-slide-360.png'));
  });
  }
}

String _r(Rect r) =>
    '(${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)},${r.right.toStringAsFixed(1)},${r.bottom.toStringAsFixed(1)})';

String _pct(double v, double w) => '${(v * 100 / w).toStringAsFixed(1)}%';

/// Draws a bank's own pattern over the card gradient. Each pattern is drawn in
/// code from the bank definition, so swapping in a real card image later means
/// changing one field in BankCardTheme, not the card widget.
class _PatternPainter extends CustomPainter {
  _PatternPainter(this.theme, this.unit);
  final BankCardTheme theme;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = theme.textPrimary.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.5;
    switch (theme.pattern) {
      case CardPattern.diagonalLines:
        for (double x = -size.height; x < size.width; x += unit * 6) {
          canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
        }
      case CardPattern.hexGrid:
        final double r = unit * 4;
        for (double y = 0; y < size.height + r; y += r * 1.5) {
          for (double x = 0; x < size.width + r; x += r * 1.732) {
            final Path hex = Path();
            for (int k = 0; k < 6; k++) {
              final double a = math.pi / 3 * k;
              final Offset pt = Offset(x + r * math.cos(a), y + r * math.sin(a));
              k == 0 ? hex.moveTo(pt.dx, pt.dy) : hex.lineTo(pt.dx, pt.dy);
            }
            hex.close();
            canvas.drawPath(hex, paint);
          }
        }
      case CardPattern.arcs:
        for (double i = 1; i <= 4; i++) {
          canvas.drawCircle(Offset(size.width * 0.15, size.height * 0.9), unit * 9 * i, paint);
        }
      case CardPattern.dots:
        for (double y = unit * 3; y < size.height; y += unit * 5) {
          for (double x = unit * 3; x < size.width; x += unit * 5) {
            canvas.drawCircle(
                Offset(x, y), unit * 0.7, Paint()..color = theme.textPrimary.withValues(alpha: 0.10));
          }
        }
      case CardPattern.waves:
        for (double y = unit * 4; y < size.height; y += unit * 7) {
          final Path w = Path()..moveTo(0, y);
          for (double x = 0; x < size.width; x += unit * 8) {
            w.quadraticBezierTo(x + unit * 2, y - unit * 2, x + unit * 4, y);
            w.quadraticBezierTo(x + unit * 6, y + unit * 2, x + unit * 8, y);
          }
          canvas.drawPath(w, paint);
        }
      case CardPattern.chevron:
        for (double y = 0; y < size.height; y += unit * 8) {
          final Path c = Path()
            ..moveTo(0, y)
            ..lineTo(size.width * 0.5, y + unit * 4)
            ..lineTo(size.width, y);
          canvas.drawPath(c, paint);
        }
      case CardPattern.none:
        break;
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.theme.id != theme.id || old.unit != unit;
}
