// المنسّق اللي بيشغّل سطح الشاشة الرئيسية من ناحية التطبيق.
//
// بيتنادى مرة واحدة من نقطة التسجيل في main.dart، وبعد كده بيمشي مع دورة
// حياة التطبيق: كل رجوع للتطبيق بيفرّغ إدخالات الودجت وينشر أرقام الشهر من
// جديد. مفيش أي خطوة هنا بتوقف فتح التطبيق أو بتظهر رسالة خطأ: الودجت
// والإدخالات حاجة إضافية، ولو فشلت التطبيق بيكمّل زي ما هو.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import 'surface_bridge.dart';
import 'surface_publisher.dart';
import 'surface_quick_save.dart';
import 'surface_store.dart';

class OraSurfaceSync with WidgetsBindingObserver {
  OraSurfaceSync._();

  static final OraSurfaceSync instance = OraSurfaceSync._();

  bool _started = false;
  bool _running = false;
  Future<Database> Function()? _database;
  SurfaceFiles? _files;
  SurfaceBridge _bridge = const MethodChannelSurfaceBridge();
  DateTime Function() _clock = DateTime.now;

  /// بيتنادى من نقطة التسجيل. مابيرجّعش `Future` عشان السطر اللي في
  /// main.dart يبقى سطر واحد ومش معلّق على أي حاجة.
  void start({
    required Future<Database> Function() database,
    SurfaceFiles? files,
    SurfaceBridge? bridge,
    DateTime Function()? clock,
  }) {
    if (_started) return;
    _started = true;
    _database = database;
    _files = files;
    _bridge = bridge ?? const MethodChannelSurfaceBridge();
    _clock = clock ?? DateTime.now;
    WidgetsBinding.instance.addObserver(this);
    unawaited(refreshNow());
  }

  /// بيتشال في الاختبار؛ التطبيق الحقيقي بيفضل مسجّل طول عمره.
  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refreshNow());
  }

  /// دورة واحدة: تفريغ الطابور، نشر الأرقام، وطلب تحديث الودجت.
  Future<void> refreshNow() async {
    if (_running) return;
    final SurfaceFiles? files = _files;
    final Future<Database> Function()? database = _database;
    if (files == null || database == null) return;
    _running = true;
    try {
      final Database db = await database();
      await QuickSaveDrainer(database: db, files: files, clock: _clock).drain();
      await SurfacePublisher(
        source: DatabaseSurfaceDataSource(db),
        files: files,
        clock: _clock,
      ).publish();
      await _bridge.refreshWidgets();
    } catch (_) {
      // القاعدة مش متاحة دلوقتي: الإدخالات بتفضل في الطابور، والودجت بيفضل
      // على آخر أرقام صحيحة بوقتها المكتوب.
    } finally {
      _running = false;
    }
  }
}
