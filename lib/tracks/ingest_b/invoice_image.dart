/// صورة الفاتورة: اختيار الصورة، وقراءة نصها.
///
/// اختيار الصورة بيعدي من منتقي النظام الموجود في التطبيق أصلاً (`file_picker`)،
/// فمفيش صلاحية جديدة ومفيش حزمة جديدة.
///
/// قراءة النص (OCR) ليها واجهة واحدة `InvoiceTextReader`. محرّك القراءة نفسه
/// مش متوصل: كل محركات القراءة العربية على الجهاز محتاجة حزمة أو ملف نموذج
/// جديد، ودي حاجة بتتقرر قبل ما تتضاف. اللي متوصل دلوقتي هو نص واضح للمستخدم
/// بدل ما الصورة تتقرا غلط وتتحفظ كحقيقة.
library;

import 'package:file_picker/file_picker.dart';

/// صورة فاتورة المستخدم اختارها.
class PickedInvoiceImage {
  const PickedInvoiceImage(this.path);

  final String path;
}

/// اختيار صورة من الجهاز.
abstract class InvoiceImagePicker {
  Future<PickedInvoiceImage?> pick();
}

/// منتقي النظام: صور بس، ومن غير نسخ الصورة جوه الذاكرة.
class FilePickerInvoiceImagePicker implements InvoiceImagePicker {
  const FilePickerInvoiceImagePicker();

  @override
  Future<PickedInvoiceImage?> pick() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final String? path = result.files.first.path;
    if (path == null || path.trim().isEmpty) return null;
    return PickedInvoiceImage(path);
  }
}

/// نص الفاتورة اللي اتقرا من الصورة.
class InvoiceOcrOutcome {
  const InvoiceOcrOutcome.read(this.text) : error = null;

  const InvoiceOcrOutcome.failed(this.error) : text = null;

  final String? text;
  final String? error;

  bool get hasText => (text ?? '').trim().isNotEmpty;
}

/// الرسالة اللي المستخدم بيشوفها لما محرّك القراءة مش موجود.
const String kInvoiceReaderMissing =
    'قراءة الفواتير من الصور محتاجة محرّك قراءة على الجهاز، وده لسه ما اتوصلش. المدخل ما اتحفظش.';

/// قراءة نص من صورة.
abstract class InvoiceTextReader {
  Future<InvoiceOcrOutcome> readText(String imagePath);
}

/// المحرّك الغايب: بيرجّع رسالة عربية واضحة، ومش بيحفظ حاجة.
class MissingInvoiceTextReader implements InvoiceTextReader {
  const MissingInvoiceTextReader();

  @override
  Future<InvoiceOcrOutcome> readText(String imagePath) async =>
      const InvoiceOcrOutcome.failed(kInvoiceReaderMissing);
}
