/// صفحة التقرير كصورة، وملف PDF من الصفحات.
///
/// الرسم بالـ`TextPainter` مش بويدجت: التقرير بيترسم من غير شجرة واجهة، فبيشتغل
/// من نفس الدالة في الشاشة وفي الاختبار، والصفحات بتتقسم على ارتفاع مقاس
/// بالظبط بدل تخمين.
///
/// الخط هو خط التطبيق (`AppTheme.fontFamily`)، فالعربي بيتشكّل صح والأرقام
/// 123 زي باقي الشاشات. المبالغ بتعدي على `formatMoney` المشترك.
library;

import 'dart:io' show ZLibCodec;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app_theme.dart';
import 'labels.dart';
import 'period.dart';
import 'pdf_writer.dart';
import 'report_model.dart';

const double _kPageWidth = 595.276;
const double _kPageHeight = 841.89;
const double _kMargin = 40;
const double _kScale = 2.2;
const double _kContentWidth = _kPageWidth - _kMargin * 2;

const Color _kInk = Color(0xFF111827);
const Color _kMuted = Color(0xFF6B7280);
const Color _kRule = Color(0xFFD1D5DB);

/// نص واحد أو سطر في جدول.
class _Block {
  _Block({
    required this.height,
    this.paint,
    this.gap = 8,
    this.onNewPage = const <_Block>[],
  });

  final double height;
  final void Function(Canvas canvas, Rect area)? paint;
  final double gap;

  /// اللي بيتحط فوق الصفحة لو السطر ده بدأ صفحة جديدة (عنوان القسم وأعمدة
  /// الجدول)، عشان الجدول اللي بيكمل على صفحة تانية يبقى مفهوم.
  final List<_Block> onNewPage;
}

/// بيرسم تقرير الفترة كملف PDF كامل.
Future<Uint8List> buildOraReportPdf(
  OraPeriodReport report, {
  required String appVersion,
  required DateTime generatedAt,
}) async {
  final List<List<_Block>> pages = _paginate(report, appVersion, generatedAt);
  final int pxWidth = (_kPageWidth * _kScale).round();
  final int pxHeight = (_kPageHeight * _kScale).round();
  final List<Uint8List> images = <Uint8List>[];

  for (int i = 0; i < pages.length; i++) {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.scale(_kScale);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _kPageWidth, _kPageHeight),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    double y = _kMargin;
    for (final _Block block in pages[i]) {
      final Rect area = Rect.fromLTWH(
        _kMargin,
        y,
        _kContentWidth,
        block.height,
      );
      block.paint?.call(canvas, area);
      y += block.height + block.gap;
    }

    final TextPainter footer = _text(
      'صفحة ${i + 1} من ${pages.length} • اتعمل في ${oraDateTimeAr(generatedAt)}',
      size: 8,
      color: _kMuted,
      align: TextAlign.center,
    );
    footer.paint(
      canvas,
      Offset(
        _kMargin + (_kContentWidth - footer.width) / 2,
        _kPageHeight - _kMargin + 8,
      ),
    );

    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(pxWidth, pxHeight);
    picture.dispose();
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    image.dispose();
    if (data == null) {
      throw StateError('تعذّر تجهيز صفحة التقرير');
    }
    images.add(
      Uint8List.fromList(
        ZLibCodec(level: 6).encode(_rgbaToRgb(data.buffer.asUint8List())),
      ),
    );
  }

  return buildOraPdfFromRgbPages(
    images,
    width: pxWidth,
    height: pxHeight,
    title: 'تقرير ${report.period.labelAr}',
  );
}

/// PDF الـrenderer بيطلّع RGBA؛ PDF محتاج RGB، والقناة الرابعة بتتشال.
Uint8List _rgbaToRgb(Uint8List rgba) {
  final int pixels = rgba.length ~/ 4;
  final Uint8List rgb = Uint8List(pixels * 3);
  for (int i = 0; i < pixels; i++) {
    rgb[i * 3] = rgba[i * 4];
    rgb[i * 3 + 1] = rgba[i * 4 + 1];
    rgb[i * 3 + 2] = rgba[i * 4 + 2];
  }
  return rgb;
}

TextPainter _text(
  String value, {
  double size = 10,
  FontWeight weight = FontWeight.w400,
  Color color = _kInk,
  TextAlign align = TextAlign.right,
  double width = _kContentWidth,
  int maxLines = 1,
  bool numbers = false,
}) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        fontFamily: AppTheme.fontFamily,
        fontSize: size,
        fontWeight: weight,
        color: color,
      ),
    ),
    // الأرقام بتترسم LTR: الرقم اللي بيبدأ بعلامة سالب لازم تفضل على شماله،
    // وإلا العلامة تطلع في آخر الرقم («75.25-») وده رقم غلط في نظر القارئ.
    textDirection: numbers ? TextDirection.ltr : TextDirection.rtl,
    textAlign: align,
    maxLines: maxLines,
    ellipsis: maxLines == 1 ? '…' : null,
    locale: const Locale('ar'),
  );
  painter.layout(maxWidth: width);
  return painter;
}

/// سطر عنوان قسم.
_Block _title(String value, {List<_Block> onNewPage = const <_Block>[]}) {
  final TextPainter painter = _text(value, size: 13, weight: FontWeight.w700);
  return _Block(
    height: painter.height,
    gap: 6,
    onNewPage: onNewPage,
    paint: (Canvas canvas, Rect area) => painter.paint(canvas, area.topLeft),
  );
}

/// سطر «عنوان … رقم»: العنوان على اليمين والرقم على الشمال.
_Block _keyValue(
  String label,
  String value, {
  FontWeight weight = FontWeight.w400,
  Color valueColor = _kInk,
}) {
  const double valueWidth = 150;
  const double labelWidth = _kContentWidth - valueWidth - 8;
  final TextPainter left = _text(label, size: 10, width: labelWidth);
  final TextPainter right = _text(
    value,
    size: 10,
    weight: weight,
    color: valueColor,
    align: TextAlign.left,
    width: valueWidth,
    numbers: RegExp(r'[0-9]').hasMatch(value),
  );
  final double height = left.height > right.height ? left.height : right.height;
  return _Block(
    height: height,
    gap: 5,
    paint: (Canvas canvas, Rect area) {
      left.paint(canvas, Offset(area.right - labelWidth, area.top));
      right.paint(canvas, Offset(area.left, area.top));
    },
  );
}

/// سطر جدول بثلاث خانات: الاسم يمين، النسبة في النص، والمبلغ شمال.
_Block _tableRow(
  String label,
  String middle,
  String amount, {
  bool header = false,
  List<_Block> onNewPage = const <_Block>[],
}) {
  const double amountWidth = 120;
  const double middleWidth = 70;
  const double labelWidth = _kContentWidth - amountWidth - middleWidth - 12;
  final FontWeight weight = header ? FontWeight.w700 : FontWeight.w400;
  final Color color = header ? _kMuted : _kInk;
  final TextPainter start = _text(
    label,
    size: 10,
    weight: weight,
    color: color,
    width: labelWidth,
    maxLines: header ? 1 : 2,
  );
  final TextPainter center = _text(
    middle,
    size: 10,
    weight: weight,
    color: color,
    align: TextAlign.center,
    width: middleWidth,
  );
  final TextPainter end = _text(
    amount,
    size: 10,
    weight: weight,
    color: color,
    align: TextAlign.left,
    width: amountWidth,
    numbers: true,
  );
  double height = start.height;
  if (center.height > height) height = center.height;
  if (end.height > height) height = end.height;
  return _Block(
    height: height,
    gap: header ? 4 : 3,
    onNewPage: onNewPage,
    paint: (Canvas canvas, Rect area) {
      start.paint(canvas, Offset(area.right - labelWidth, area.top));
      center.paint(
        canvas,
        Offset(area.right - labelWidth - middleWidth, area.top),
      );
      end.paint(canvas, Offset(area.left, area.top));
    },
  );
}

/// سطر ملاحظة بيلتف على كذا سطر.
_Block _note(String value) {
  final TextPainter painter = _text(
    value,
    size: 9,
    color: _kMuted,
    maxLines: 4,
  );
  return _Block(
    height: painter.height,
    gap: 3,
    paint: (Canvas canvas, Rect area) => painter.paint(canvas, area.topLeft),
  );
}

_Block _rule() => _Block(
  height: 1,
  gap: 10,
  paint: (Canvas canvas, Rect area) => canvas.drawLine(
    Offset(area.left, area.top),
    Offset(area.right, area.top),
    Paint()
      ..color = _kRule
      ..strokeWidth = 0.7,
  ),
);

_Block _space(double height) => _Block(height: height, gap: 0);

List<List<_Block>> _paginate(
  OraPeriodReport report,
  String appVersion,
  DateTime generatedAt,
) {
  final List<_Block> blocks = <_Block>[];
  final TextPainter title = _text(
    'تقرير الفترة',
    size: 20,
    weight: FontWeight.w700,
  );
  blocks.add(
    _Block(
      height: title.height,
      gap: 4,
      paint: (Canvas canvas, Rect area) => title.paint(canvas, area.topLeft),
    ),
  );
  final TextPainter periodLine = _text(
    '${report.period.labelAr} • ${oraDaysLabel(report.period.dayCount)}',
    size: 11,
  );
  blocks.add(
    _Block(
      height: periodLine.height,
      gap: 4,
      paint: (Canvas canvas, Rect area) =>
          periodLine.paint(canvas, area.topLeft),
    ),
  );
  blocks.add(
    _note('اتعمل في ${oraDateTimeAr(generatedAt)} • نسخة التطبيق $appVersion'),
  );
  blocks.add(_rule());

  blocks.add(_title('الملخص'));
  blocks.add(_keyValue('الدخل', oraMoney(report.income, withCurrency: false)));
  blocks.add(
    _keyValue('المصروف', oraMoney(report.expenseGross, withCurrency: false)),
  );
  blocks.add(
    _keyValue('الاسترداد', oraMoney(report.refund, withCurrency: false)),
  );
  blocks.add(
    _keyValue(
      'الصافي',
      oraMoney(report.net, withCurrency: false),
      weight: FontWeight.w700,
    ),
  );
  blocks.add(_keyValue('عدد الحركات', oraCount(report.transactionCount)));
  if (report.firstAt != null && report.lastAt != null) {
    blocks.add(
      _keyValue(
        'من أول حركة لآخرها',
        '${oraDateAr(report.firstAt!)} إلى ${oraDateAr(report.lastAt!)}',
      ),
    );
  }
  blocks.add(_note('المبالغ بالجنيه المصري زي ما الرسايل كتبتها.'));
  blocks.add(_space(4));

  // التصنيفات.
  final _Block categoryHeader = _tableRow(
    'التصنيف',
    'النسبة',
    'المبلغ',
    header: true,
  );
  final List<_Block> categoryTitle = <_Block>[_title('المصروف حسب التصنيف')];
  blocks.addAll(categoryTitle);
  if (report.categories.isEmpty) {
    blocks.add(_note('مفيش مصروف في الفترة دي.'));
  } else {
    blocks.add(categoryHeader);
    for (final OraReportLine line in report.categories) {
      blocks.add(
        _tableRow(
          line.label,
          '${line.sharePercent}%',
          oraMoney(line.amount, withCurrency: false),
          onNewPage: <_Block>[...categoryTitle, categoryHeader],
        ),
      );
    }
  }
  blocks.add(_space(4));

  // أكبر المتاجر.
  if (report.merchants.isNotEmpty) {
    final _Block merchantHeader = _tableRow(
      'المتجر',
      'مرات',
      'المبلغ',
      header: true,
    );
    final List<_Block> merchantTitle = <_Block>[_title('أكبر المتاجر')];
    blocks.addAll(merchantTitle);
    blocks.add(merchantHeader);
    for (final OraReportLine line in report.merchants) {
      blocks.add(
        _tableRow(
          line.label,
          oraCount(line.count),
          oraMoney(line.amount, withCurrency: false),
          onNewPage: <_Block>[...merchantTitle, merchantHeader],
        ),
      );
    }
    blocks.add(_space(4));
  }

  // الحسابات.
  final _Block accountHeader = _tableRow(
    'الحساب',
    'حركات',
    'الصافي',
    header: true,
  );
  final List<_Block> accountTitle = <_Block>[_title('الحسابات في الفترة')];
  blocks.addAll(accountTitle);
  if (report.accounts.isEmpty) {
    blocks.add(_note('مفيش حسابات مسجّلة.'));
  } else {
    blocks.add(accountHeader);
    for (final OraReportAccountLine line in report.accounts) {
      blocks.add(
        _tableRow(
          line.label,
          oraCount(line.count),
          oraMoney(line.net, withCurrency: false, signed: true),
          onNewPage: <_Block>[...accountTitle, accountHeader],
        ),
      );
    }
  }
  blocks.add(_space(4));

  // اللي التقرير مش عارفه.
  blocks.add(_title('اللي التقرير مش عارفه'));
  for (final String unknown in report.unknowns) {
    blocks.add(_note('• $unknown'));
  }

  // التقسيم على صفحات.
  final List<List<_Block>> pages = <List<_Block>>[];
  List<_Block> current = <_Block>[];
  double y = _kMargin;
  const double bottom = _kPageHeight - _kMargin + 2;

  void startPage() {
    pages.add(current);
    current = <_Block>[];
    y = _kMargin;
  }

  for (final _Block block in blocks) {
    final double needed = block.height + block.gap;
    if (current.isNotEmpty && y + needed > bottom) {
      startPage();
      for (final _Block extra in block.onNewPage) {
        current.add(extra);
        y += extra.height + extra.gap;
      }
    }
    current.add(block);
    y += needed;
  }
  if (current.isNotEmpty) pages.add(current);
  if (pages.isEmpty) pages.add(<_Block>[]);
  return pages;
}
