// صورة فاتورة الصاغة: بتتحفظ كملف جانب قاعدة البيانات، والصف بيشيل مسارها.
//
// ليه ملف مش BLOB جوّه قاعدة البيانات: الصورة ممكن تكون ميجابايتات، وقاعدة
// البيانات دي بتتقرا كلها في شغل النسخ والتصدير — صورة جوّاها بتتقل الشغل
// كله. الملف بيتكتب في مجلد التطبيق الخاص (نفس مكان قاعدة البيانات)، فمفيش
// صلاحية تخزين زيادة ولا حاجة بتطلع بره التطبيق.
library;

import 'dart:io';

import 'package:sqflite/sqflite.dart';

class InvoicePhotoStore {
  InvoicePhotoStore({String? baseDirectory}) : _baseDirectory = baseDirectory;

  /// مجلد الاختبار (لو موجود) بدل مكان قاعدة البيانات الحقيقي.
  final String? _baseDirectory;

  static const String _folder = 'ora_wealth_invoices';

  Future<String> _folderPath() async {
    final String base = _baseDirectory ?? await getDatabasesPath();
    final Directory dir = Directory('$base/$_folder');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir.path;
  }

  /// بيحفظ الصورة وبيرجّع مسارها. الامتداد ثابت `.jpg` لأن المنتقي بيرجّع
  /// بايتات الصورة زي ما هي، والصورة بتتعرض عن طريق `Image.file`.
  Future<String> save(List<int> bytes, {required DateTime now}) async {
    final String folder = await _folderPath();
    final String path =
        '$folder/invoice-${now.millisecondsSinceEpoch}.jpg';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  Future<void> delete(String? path) async {
    if (path == null || path.isEmpty) return;
    final File file = File(path);
    if (file.existsSync()) {
      try {
        await file.delete();
      } on FileSystemException {
        // الصورة مش موجودة أو مقفولة: الصف بيتشال برضه، وده مش سبب يفشل
        // الحذف.
      }
    }
  }

  bool exists(String? path) =>
      path != null && path.isNotEmpty && File(path).existsSync();
}
