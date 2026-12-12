# v7 — نقل الشغل المالي على سلسلة البيلد

الفرع: `work/v7-migration`، متفرّع من `origin/release/1.3.0` @ `d02fe45` (وهو فرع الشيب، `version: 6`).
مفيش دمج لسلسلة `work/checklist-finance`، ومفيش push على أي فرع.

## القرار المحفوظ

- رقم واحد: `version: 7`. سلسلة البيلد زي ما هي (v3 `closed_at`، v4 `custom_categories`، v5 `app_meta`، v6 `backfillOperationLabels`)، وخطوة واحدة جديدة `migrateV6ToV7` بعدها.
- `onCreate` بيكتب v7 من الأول، فأي تثبيت جديد بيبدأ بالعمودين.
- **عمودين بس:** `balance_applied INTEGER NOT NULL DEFAULT 0` و`category_source TEXT NOT NULL DEFAULT 'legacy'`.
- **نظام تصنيفات واحد:** `custom_categories` بتاع البيلد. مفيش جدول `categories`، مفيش `seedCategories`، ومفيش `transactions.category_id`. اللي بيتنقل هو `category_source` بس.
- الترحيل idempotent: بيقرا `PRAGMA table_info(transactions)` قبل أي `ALTER`.

ليه الرقم مش بينزل: أي جهاز عليه 1.3.0 عنده ملف v6. لو الكود المدموج أعلن رقم أقل، sqflite بيرمي `Can't downgrade database from version 6 to 3` والتطبيق مش بيفتح قاعدته.

## الفيكستشر: `test/fixtures/db_v6_full.db`

**متولّد من كود 1.3.0 نفسه، مش مكتوب بالإيد.** المولّد `tool/make_db_v6_fixture_test.dart` بيفتح قاعدة بكود الإصدار القديم وبيزرع بيانات عبر الـAPI بتاعته (`addAccount`, `processIncomingSms`, `addCustomCategory`, `setLastInboxImportAt`, `replaceAccountWithNewIdentity`)، وبعدين بينسخ الملف كما هو.

السبب: أي فيكستشر مكتوب بالإيد بيتكتب على نفس فهم اللي كتب الترحيل، فأي غلط في الفهم بيتكرر في الاتنين والاختبار يبقى أخضر على غلط. الفيكستشر المتولّد من الكود القديم هو الشاهد المستقل الوحيد.

المولّد **بره `test/`** عن قصد: لو كان جوه، الطقم بعد v7 هيعيد تشغيله ويكتب فيكستشر v7 فوق الاسم القديم، والاختبار يبقى بيقارن v7 بـv7 ويعدّي من غير ما يثبت حاجة.

المحتوى وقت التوليد: `version=6`, `accounts=5`, `transactions=8`, `custom_categories=2`, `app_meta=1`، 36864 بايت، `sha256=976ce7c589cf1b9b83df8743f0fb2534fe61c70cfd86d62373e49f312bfee014`.
إعادة التوليد (على فرع فيه v6): `flutter test tool/make_db_v6_fixture_test.dart`.

## حالة البوابة

| # | البند | الحالة | الدليل |
|---|---|---|---|
| ١ | ترحيل v6→v7 من غير ما رصيد يتحرك | ✅ | `test/v7_migration_test.dart` — «gate 1»: نفس عدد الصفوف في `accounts`/`transactions`/`custom_categories`/`app_meta`، كل صف بنفس المبلغ والتصنيف والمرسل والمفتاح، `balance_applied = 0` و`category_source = 'legacy'` على كلهم، الخمس أرصدة بالقرش، الحساب المقفول لسه مقفول، وكل تصنيف محفوظ بيتحل عبر `categoryById` |
| ٢ | فتح ملف v6 مابيرميش downgrade | ✅ | «gate 2»: `user_version` بقى 7 والصفوف موجودة، من غير أي `DatabaseException` |
| ٣ | كاتب واحد لـ`balance_applied` | ✅ | «gate 3»: صف بحساب مطابق = 1، استيراد تاريخي = 0 والرصيد واقف، صف بلا حساب = 0 و`account_id` فاضي، وإعادة نفس الدفعة مابتخصمش تاني |
| ٤ | النسخ الاحتياطي في الاتجاهين | ✅ | «gate 4»: نسخة من غير `balance_applied` و`category_source` بترجع من غير كراش، الحقول الغايبة بتاخد الافتراضي (0 و`legacy`) ومش بتتحسب صفر مالي، استعادتها مرتين مابتكررش صفوف، ونسخة v7 الكاملة بترجع زي ما هي |
| ٥ | اختبارات البيلد على الشجرة المدموجة | ✅ | `label_backfill_test`, `first_run_test`, `database_migration_test`, `custom_categories_test`: 12/12 ناجحين بعد v7 |
| ٦ | ترقية على جهاز فوق 1.3.0 | ❌ | محتاج خطوة في `.github/workflows/emulator-ubuntu.yml`: تثبيت 1.3.0، استيراد رسائل، تثبيت المدموج فوقه. مش في ملفاتي |
| ٧ | نظام تصنيفات واحد | ✅ | «gate 7»: `sqlite_master` فيه جدول تصنيفات واحد `custom_categories`، مفيش `category_id`، والسورس مافيهوش `CREATE TABLE categories` ولا `seedCategories` |

`09a` بتاع مسار أ (v1→3 على سلسلته) مش بديل عن (١): ده بيثبت سلسلة تانية، والبوابة بتثبت الانتقال من ملف البيلد الحقيقي.

## معنى ✅ هنا

الشهادة **محلية**: Flutter 3.50.3، على قاعدة الفرع دي. الاختبارات دي مشغّلتش على CI، ومسار أ متأخر عن البيلد بـ120 كوميت (`git rev-list --count HEAD..origin/release/1.3.0`). البند ٦ هو اللي بيحوّل الشهادة لشهادة جهاز.

## إصلاح مصاحب في نفس الفرع

`restoreBackupJson` مابقتش بتكتب رصيد حساب موجود: بتعمل الحسابات الناقصة وتضيف الصفوف وتسيب رصيد الموجود. استعادة نسخة قديمة بعد استيراد رسائل جديدة كانت بترجّع الرصيد لقيمة النسخة والمعاملات بتفضل، فالحساب يبقى مش متسق مع حركاته.
