// صفوف السطح في الإعدادات: مفتاح التأكيد قبل الحفظ السريع، وسطر إضافة الودجت.
//
// المفتاح ده هو نفسه اللي الجانب الأندرويدي بيقراه من settings.json، فاللي
// المستخدم بيقفله هنا هو اللي بيقفله في ورقة الإضافة السريعة كمان — مفيش
// نسختين من الإعداد.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import 'surface_bridge.dart';
import 'surface_store.dart';

class OraSurfaceSettingsRows extends StatefulWidget {
  const OraSurfaceSettingsRows({super.key, this.files, this.bridge});

  /// بيتحط في الاختبار بمجلد مؤقت؛ التطبيق بيسيبه `null` وبياخد مجلده.
  final SurfaceFiles? files;

  final SurfaceBridge? bridge;

  @override
  State<OraSurfaceSettingsRows> createState() => _OraSurfaceSettingsRowsState();
}

class _OraSurfaceSettingsRowsState extends State<OraSurfaceSettingsRows> {
  SurfaceFiles? _files;
  SurfaceSettings _settings = const SurfaceSettings();
  bool _loaded = false;
  bool _saving = false;
  String? _notice;

  SurfaceBridge get _bridge =>
      widget.bridge ?? const MethodChannelSurfaceBridge();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final SurfaceFiles files =
          widget.files ?? SurfaceFiles(await oraSurfaceDirectory());
      final SurfaceSettings settings = await files.readSettings();
      if (!mounted) return;
      setState(() {
        _files = files;
        _settings = settings;
        _loaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _settings = const SurfaceSettings();
        _loaded = true;
        _notice = 'مش قادر أقرا إعداد الودجت دلوقتي. جرّب تفتح الشاشة تاني.';
      });
    }
  }

  Future<void> _toggleConfirm(bool value) async {
    final SurfaceSettings next = _settings.copyWith(confirmBeforeSave: value);
    setState(() {
      _settings = next;
      _saving = true;
      _notice = null;
    });
    try {
      final SurfaceFiles? files = _files;
      if (files != null) await files.writeSettings(next);
      await _bridge.refreshWidgets();
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'الإعداد ما اتحفظش. جرّب تاني.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _requestPin() async {
    final bool opened = await _bridge.requestPinWidget();
    if (!mounted) return;
    setState(() {
      _notice = opened
          ? 'اختار «محفظتي» من النافذة اللي فتحت، وحطّ الودجت على الشاشة.'
          : 'الشاشة دي مش بتسمح بالإضافة من جوّه التطبيق. اضغط مطوّل على '
                'الشاشة الرئيسية، اختار «الودجت»، وبعدين «محفظتي».';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const ListTile(
        key: Key('ora-surface-loading'),
        leading: Icon(AppIcons.squaresFour),
        title: Text('ودجت الشاشة الرئيسية'),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SwitchListTile(
          key: const Key('ora-surface-confirm-switch'),
          value: _settings.confirmBeforeSave,
          onChanged: _saving
              ? null
              : (bool value) => unawaited(_toggleConfirm(value)),
          secondary: const Icon(AppIcons.shieldCheck),
          title: const Text('تأكيد البصمة قبل الحفظ السريع'),
          subtitle: Text(
            _settings.confirmBeforeSave
                ? 'أي إدخال من الودجت بيسأل «إنت إنت؟» قبل ما يتسجل'
                : 'الحفظ من الودجت بيمشي من غير سؤال',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 11,
            ),
          ),
        ),
        const Divider(height: 1),
        ListTile(
          key: const Key('ora-surface-pin'),
          leading: const Icon(AppIcons.squaresFour),
          title: const Text('أضف ودجت محفظتي للشاشة الرئيسية'),
          subtitle: Text(
            'ملخص الشهر، وزرارين للإضافة السريعة',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 11,
            ),
          ),
          trailing: const Icon(AppIcons.caretLeft),
          onTap: () => unawaited(_requestPin()),
        ),
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              _notice!,
              key: const Key('ora-surface-notice'),
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 11,
              ),
            ),
          ),
      ],
    );
  }
}
