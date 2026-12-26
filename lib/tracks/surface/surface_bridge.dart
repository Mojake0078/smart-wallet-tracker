// القناة اللي التطبيق بيطلب بيها من أندرويد حاجتين مالوش غيرهم:
// يحدّث الودجت حالاً بعد ما الأرقام تتنشر، ويفتح نافذة تثبيت الودجت.
//
// القناة اختيارية: لو نقطة التسجيل في MainActivity لسه ما اتضافتش، التطبيق
// بيكمّل عادي، والودجت بياخد الأرقام في تحديثه الدوري. الفشل هنا ما بيوصلش
// للمستخدم وما بيوقفش حاجة.
import 'package:flutter/services.dart';

abstract class SurfaceBridge {
  /// بيطلب من أندرويد يعيد رسم ودجت السطح.
  Future<void> refreshWidgets();

  /// بيفتح نافذة النظام اللي بتثبت الودجت على الشاشة الرئيسية.
  /// `true` لو النافذة اتفتحت.
  Future<bool> requestPinWidget();
}

class MethodChannelSurfaceBridge implements SurfaceBridge {
  const MethodChannelSurfaceBridge();

  static const MethodChannel channel = MethodChannel('smart_wallet/surface');

  @override
  Future<void> refreshWidgets() async {
    try {
      await channel.invokeMethod<void>('refreshWidgets');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Future<bool> requestPinWidget() async {
    try {
      final Object? result = await channel.invokeMethod<Object?>(
        'requestPinWidget',
      );
      return result == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
