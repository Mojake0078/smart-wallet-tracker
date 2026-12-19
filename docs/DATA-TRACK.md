# مسار البيانات (ORA data): تسليم

فرع `work/ora-data`، متفرّع من `work/ora-1.0` عند `c3c600c`.

## اللي المسار بيعمله

| البند | الشاشة | الملفات |
|---|---|---|
| 41 تقارير PDF وإكسل لأي فترة | `OraReportsPage` | `ora_period.dart`، `ora_report_model.dart`، `ora_pdf.dart`، `ora_pdf_writer.dart`، `ora_xlsx.dart`، `ora_report_files.dart` |
| 44 جرد الحساب بسجل وتذكير | `OraReconPage` | `ora_recon.dart`، `ora_recon_notifier.dart` |
| 48 دليل بنوك ومحافظ بلوجو | `OraBankDirectoryPage` | `ora_banks_abroad.dart` |
| 52 تصدير الحركات CSV وإكسل | `OraExportPage` | `ora_export.dart` |

والصف اللي بيفتحهم: `ora_data_hub_page.dart` (فيه `oraDataTrack` و
`oraDataSettingsRow`).

## السطر اللي مسار الدمج بيضيفه

في `lib/tracks/track_registry.dart`:

```dart
const List<OraTrack> oraTracks = <OraTrack>[
  oraDataTrack,
];
```

## اللي اتحفظ فين

- دفتر الجرد في `app_meta` تحت المفتاح `ora.data.recon.v1`. مفيش تعديل على
  سكيما القاعدة، ومفيش تعديل على `lib/main.dart` ولا `lib/settings_page.dart`.
- مفيش حزمة جديدة: الـxlsx بيتكتب في `ora_xlsx.dart` (ZIP بتخزين + XML)،
  والـPDF في `ora_pdf_writer.dart` (صفحات صور RGB مضغوطة + بنية PDF).

## الاختبارات

`flutter test test/tracks/` — 69 اختبار: أرقام التقرير، ملف PDF حقيقي بيترسم،
ملف إكسل مقروء، CSV، أحكام الجرد، الدفتر، التذكير، بيانات البنوك، البحث،
والشاشات نفسها (ضغط الأزرار والحوارات)، ولقطات في `test/failures/ora-data/`.

## حدود معروفة

- PDF صفحات مصوّرة: الشكل مضمون والنص مش بيتحدد بالماوس. لو محتاج نص
  قابل للنسخ، ده محتاج حزمة PDF (سؤال للمستخدم) أو كتابة تشكيل عربي كامل.
- دليل البنوك بره مصر بعلامة محايدة، مفيش لوجوهات جديدة: حق استخدام اللوجو
  مش معانا.
- ORA بتقول 537 بنك في 19 دولة و154 لوجو. اللي هنا 138 بنك ومحفظة في 8 دول،
  منهم 42 بلوجو مرخّص (المصري). الباقي محتاج مصدر لوجوهات مرخّص.
- التذكير إشعار محلي غير دقيق التوقيت (inexactAllowWhileIdle) زي تذكير
  الاشتراكات، مش دقيق بالثانية.
