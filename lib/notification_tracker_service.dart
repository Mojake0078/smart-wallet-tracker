// متابعة إشعارات البنوك: الاستماع، الفلترة، وتحويل الإشعار لاستيراد.
// اتقالت من lib/main.dart في بند ٥٦ مرحلة ٤ زي ما هي، وmain بيعمل import+export.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:permission_handler/permission_handler.dart';

import 'database_service.dart';
import 'notification_sources.dart';
import 'sms_inbox.dart';

class NotificationTrackerService {
  /// الحزم اللي بندخلها الشرط بتاع المبلغ: تطبيق شركة فيه محفظة جواه، وبيبعت
  /// معاها فواتير وإعلانات، فالمبلغ هو اللي بيفرّق الإشعار.
  static const Set<String> _walletAppsNeedingAmount = <String>{
    'com.emeint.android.myservices',
    'com.etisalat.flous',
    'com.orange.mobinilandme',
  };

  /// عملة مكتوبة: الرمز أو الكلمة، قبل المبلغ أو بعده.
  static const String _currency = r'(?:جم|جنيه|ج\.م|EGP|L\.?E)';

  /// مبلغ مكتوب بعملته: «500 جم»، «جم 500»، «1,250.75 EGP».
  static final RegExp _amountWithCurrency = RegExp(
    '$_currency\\s*[:\\-]?\\s*\\d[\\d,]*\\.?\\d{0,2}'
    '|\\d[\\d,]*\\.?\\d{0,2}\\s*$_currency',
    caseSensitive: false,
  );

  /// مبلغ بخانتين عشريتين من غير عملة («500.00»): دي الصيغة اللي البنوك
  /// بتكتب بيها المبلغ، والنسبة المئوية («20%») مابتتحسبش.
  static final RegExp _twoDecimals = RegExp(r'\d[\d,]*[.,]\d{2}(?!\s*%)');

  /// هل النص فيه مبلغ؟ الشرط ده هو عزل المحافظ التلاتة: الإشعار اللي مالوش
  /// مبلغ مش إشعار معاملة، فمابيتقراش أصلاً.
  ///
  /// المبلغ = رقم **بعملة** (جم/جنيه/ج.م/EGP/LE قبله أو بعده)، أو رقم
  /// بخانتين عشريتين (500.00) زي ما البنوك بتكتب. الرقم اللي جوه نسبة مئوية
  /// («خصم 20%») أو رقم في عرض من غير عملة مابيتحسبش مبلغ، فالعرض مايتقراش.
  @visibleForTesting
  static bool notificationCarriesAmount(String? body) {
    final String text = (body ?? '').trim();
    if (text.isEmpty) return false;
    return _amountWithCurrency.hasMatch(text) || _twoDecimals.hasMatch(text);
  }

  /// هل الإشعار ده مصدر تاني لنفس الرسالة، ولا مصدر وحيد؟
  ///
  /// إشعار تطبيق رسايل هو الرسالة نفسها: لو التطبيق قادر يقرا صندوق النظام،
  /// الرسالة بتوصله مرتين — مرة من مستقبل الرسايل ومرة من الإشعار. ونص الإشعار
  /// ساعات مختصر أو منسّق غير النص الأصلي، فالمفتاح مابيتطابقش وبيتسجل صفين
  /// لنفس العملية. فإشعار الرسايل بيتساب للصندوق، والصندوق هو اللي بيستوردها
  /// (حتى لو التطبيق كان مقفول وقت وصولها).
  ///
  /// إنستاباي مش تطبيق رسايل: إشعاره هو المصدر الوحيد، فبيفضل يتقرا، بس
  /// مابننسبهوش لبنك من الحزمة (نسبة التحويل لبنك تخمين).
  ///
  /// وتطبيقات البنوك بتيجي من `notification_sources.dart` — قايمة مكتوبة
  /// بإيد، حزمة حزمة، وكل حزمة وبنكها. القراءة مش على كل حزمة على الموبايل.
  ///
  /// والمحافظ التلاتة (101/102/103) ليهم شرط زيادة: النص لازم فيه مبلغ، عشان
  /// الحزمة دي بتاعت الشركة كلها وبتاخد فواتير وإعلانات. الباقي زي ما هو.
  @visibleForTesting
  static bool shouldReadNotification(
    String packageName, {
    required bool smsPermissionGranted,
    String? body,
  }) {
    final bool messageApp = isMessageNotificationPackage(packageName);
    final bool known =
        messageApp ||
        bankNotificationSource(packageName) != null ||
        isUnattributedNotificationPackage(packageName) ||
        _walletAppsNeedingAmount.contains(packageName);
    if (!known) return false;
    if (smsPermissionGranted && messageApp) return false;
    if (_walletAppsNeedingAmount.contains(packageName)) {
      return notificationCarriesAmount(body);
    }
    return true;
  }

  static Function? _onNewTransactionCallback;
  static StreamSubscription<dynamic>? _notificationSubscription;

  /// إشعار واحد وصل من حزمة: بيتحوّل لمعاملة ولا بيتساب؟
  ///
  /// المسار كله في مكان واحد — الفلترة، ومين المُرسل، والتسجيل، والنسخة
  /// الاحتياطية — عشان الاختبار يمشي نفس الطريق اللي الإشعار بيمشيه في
  /// التطبيق، مش نسخة تانية منه. [save] بيتساب للاختبار.
  ///
  /// [save] بيرجّع [InboxImportOutcome] مش bool: التلات نتايج (اتسجل / مكرر /
  /// مرفوض) كانوا بيتحوّلوا لـ«اتسجل ولا لأ»، فالإشعار اللي المحلّل رفضه كان
  /// بيرجع false ويتشال من غير أي نسخة. الإشعار مش ملف على الجهاز زي طابور
  /// الرسايل، فمفيش نسخة تانية أصلاً. المرفوض بيتحفظ في قايمة المراجعة قبل ما
  /// الدالة ترجّع false، بنفس المخزن اللي الطابور بيستخدمه.
  ///
  /// وقت الالتقاط ([capturedAt]) بيدخل صف المراجعة بس، ومابيتعدّاش
  /// لـ[DatabaseService.importSms]: هناك `receivedAt` بيغلب تاريخ النص، فتمريره
  /// كان بيغير تاريخ المعاملة. تاريخ المعاملة بيفضل زي ما هو النهاردة.
  @visibleForTesting
  static Future<bool> handleNotification(
    String packageName, {
    String? title,
    String? content,
    int? notificationId,
    required bool smsPermissionGranted,
    DateTime? capturedAt,
    Future<InboxImportOutcome> Function(String sender, String body)? save,
    Future<int> Function(List<InboxSms> messages)? quarantine,
  }) async {
    if (!shouldReadNotification(
      packageName,
      smsPermissionGranted: smsPermissionGranted,
      body: content,
    )) {
      return false;
    }
    // تطبيق بنك: الحزمة بتقول البنك، فالمُرسل مايفضلش جملة زي «تنبيه».
    // تطبيق رسايل أو إنستاباي: العنوان هو اللي بيقول، ومابنضيفش بنك من عندنا.
    final BankNotificationSource? source = bankNotificationSource(packageName);
    final String sender = source == null
        ? (title ?? 'Unknown')
        : notificationSenderName(source, title);
    final String body = content ?? '';
    final InboxImportOutcome outcome =
        await (save ??
            (String sender, String body) =>
                DatabaseService.instance.importSms(sender, body))(sender, body);
    if (outcome == InboxImportOutcome.rejected) {
      // نسخة قبل ما نرجّع false. لو الحفظ نفسه فشل، الرسالة بتضيع زي الأول،
      // بس بنقولها في اللوج بدل ما نسكت.
      final DateTime at = capturedAt ?? DateTime.now();
      try {
        await (quarantine ??
            DatabaseService.instance.quarantineRejectedMessages)(<InboxSms>[
          InboxSms(
            sender: sender,
            body: body,
            receivedAt: at.toIso8601String(),
            parts: 1,
            source: 'notification:$packageName',
            // الحزمة ومعرّف الإشعار جوّه المفتاح: إشعارين من غير عنوان من
            // نفس الحزمة في نفس اللحظة صفين مش صف واحد.
            identity: 'notification:$packageName#${notificationId ?? ''}',
          ),
        ]);
      } catch (error) {
        debugPrint('Notification quarantine failed for $packageName: $error');
      }
      return false;
    }
    if (outcome == InboxImportOutcome.saved) _onNewTransactionCallback?.call();
    return outcome == InboxImportOutcome.saved;
  }

  // Never open Android Settings during app startup. Notification access is
  // special access and requires a user action; prompting during initialization
  // can background the app and block startup/integration tests indefinitely.
  static Future<bool> requestAccess() async {
    if (!Platform.isAndroid) return false;
    try {
      await NotificationListenerService.requestPermission();
    } catch (error) {
      debugPrint('Notification access request failed: $error');
    }
    return _attachListenerIfGranted();
  }

  static Future<void> initialize(Function onNewTransactionCallback) async {
    if (!Platform.isAndroid) return;
    _onNewTransactionCallback = onNewTransactionCallback;
    await _attachListenerIfGranted();
  }

  static Future<bool> _attachListenerIfGranted() async {
    if (!Platform.isAndroid) return false;
    bool isGranted = false;
    try {
      isGranted = await NotificationListenerService.isPermissionGranted();
    } catch (error) {
      debugPrint('Notification access status unavailable: $error');
    }
    if (!isGranted) {
      await _notificationSubscription?.cancel();
      _notificationSubscription = null;
      return false;
    }
    if (_notificationSubscription != null) return true;

    _notificationSubscription = NotificationListenerService.notificationsStream
        .listen(
          (event) async {
            final String? packageName = event.packageName;
            if (packageName == null) return;
            bool smsGranted = false;
            try {
              smsGranted = (await Permission.sms.status).isGranted;
            } catch (error) {
              debugPrint('SMS permission check failed: $error');
            }
            if (!shouldReadNotification(
              packageName,
              smsPermissionGranted: smsGranted,
              body: event.content,
            )) {
              return;
            }
            await handleNotification(
              packageName,
              title: event.title,
              content: event.content,
              notificationId: event.id,
              smsPermissionGranted: smsGranted,
            );
          },
          onError: (Object error, StackTrace stackTrace) {
            // الحالة الحقيقية هي _notificationSubscription؛ مفيش داعي لعلامة تانية
            // بتتكتب ومحدش بيقراها.
            debugPrint('Notification stream error: $error');
          },
          onDone: () {
            _notificationSubscription = null;
          },
        );
    return true;
  }
}
