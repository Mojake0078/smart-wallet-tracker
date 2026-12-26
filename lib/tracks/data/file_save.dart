/// حفظ الملفات اللي التطبيق بيولّدها: منتقي النظام الأول، والمشاركة لو
/// المنتقي رفض.
///
/// التطبيق مالوش صلاحية إنترنت، فمفيش رفع ولا إرسال تلقائي: الملف بيتكتب
/// على الجهاز بمكان يختاره المستخدم، وهو اللي يبعته.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

/// نتيجة محاولة الحفظ.
enum OraSaveResult {
  /// الملف اتكتب.
  saved,

  /// المستخدم قفل المنتقي من غير ما يحفظ.
  cancelled,

  /// حصل خطأ (منتقي مش متاح، أو مساحة، أو صلاحية).
  failed,
}

/// طلب حفظ واحد.
class OraFileRequest {
  const OraFileRequest({
    required this.fileName,
    required this.bytes,
    required this.mimeType,
    required this.dialogTitle,
    this.shareSubject = '',
  });

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
  final String dialogTitle;
  final String shareSubject;
}

/// الواجهة اللي الشاشات بتستخدمها. الاختبار بيحط مكانها نسخة بتسجّل الطلب
/// بدل ما تفتح منتقي النظام.
typedef OraFileSaver = Future<OraSaveResult> Function(OraFileRequest request);

/// الحفظ الحقيقي: منتقي النظام، ولو رفض بنشارك الملف من شيت المشاركة.
Future<OraSaveResult> saveOraFile(OraFileRequest request) async {
  try {
    final String? path = await FilePicker.platform.saveFile(
      dialogTitle: request.dialogTitle,
      fileName: request.fileName,
      type: FileType.any,
      bytes: request.bytes,
    );
    if (path == null) return OraSaveResult.cancelled;
    return OraSaveResult.saved;
  } catch (error) {
    debugSaveError('PICKER_FAILED', error);
  }

  // منتقي النظام مش مضمون على كل جهاز؛ المشاركة بتوصل لنفس المكان.
  try {
    final Directory dir = await Directory.systemTemp.createTemp('ora-data');
    final File file = File(p.join(dir.path, request.fileName));
    await file.writeAsBytes(request.bytes, flush: true);
    await Share.shareXFiles(
      <XFile>[XFile(file.path, mimeType: request.mimeType)],
      subject: request.shareSubject.isEmpty
          ? request.fileName
          : request.shareSubject,
    );
    return OraSaveResult.saved;
  } catch (error) {
    debugSaveError('SHARE_FAILED', error);
    return OraSaveResult.failed;
  }
}

/// تشخيص من غير ما يوقف الشاشة: الفشل بيرجع للمستخدم كرسالة، ومش بيتبلع.
void debugSaveError(String tag, Object error) {
  // ignore: avoid_print
  print('ORA_DATA_$tag >>> $error');
}
