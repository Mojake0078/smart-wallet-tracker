# الحراس اللي بتقرا الشجرة — جرد

كل اختبار هنا بيقرا ملفات من الريبو بدل ما يستدعي كود. ده بيخلّيه حارس، وبيخلّيه
هش: الملف بيتسمى غيره، أو يتنقل، أو يتضاف، والحارس يا إما بيقع يا إما بيسكت
وهو مش شايف حاجة. الجرد ده بيسمّي كل واحد وبيقوله إيه اللي بيكسره.

| # | الحارس | بيقرا إيه | بيعتمد على الاسم؟ | بيكسر إمتى |
|---|--------|-----------|-------------------|-------------|
| ١ | `test/harness_theme_guard_test.dart` | كل `.dart` تحت `test/` | **كان**: allowlist بأسماء ملفات. **بقى**: سلوك + إعلان جوّه الملف | كان بيقع على أي إعادة تسمية، وكان أعمى عن `test/tracks/` (٣٢ ملف) |
| ٢ | `test/no_personal_name_test.dart` | كل `.dart` تحت `lib/` | قايمة أسماء ممنوعة | أي نص بيظهر للمستخدم بره `lib/` (زي `android/.../strings.xml` أو `assets/`) مش مشمول |
| ٣ | `tool/verify.sh` | ٤ مسارات اختبار مكتوبة بالاسم | **آه** | إعادة تسمية `bank_formats_test.dart` أو `financial_integrity_test.dart` أو `database_migration_test.dart` أو `parser_accuracy_test.dart` بتكسر البوابة |
| ٤ | `test/app_info_test.dart` | `pubspec.yaml` + `CHANGELOG.md` + `lib/settings_page.dart` | **آه** | نقل `CHANGELOG.md` أو `settings_page.dart`، أو تحويل الشاشة لملف تاني |
| ٥ | `test/whats_new_test.dart` / `whats_new_screen_test.dart` / `changelog_facts_test.dart` | `CHANGELOG.md` | **آه** | أي تغيير في مكان السجل أو صيغته |
| ٦ | `test/benchmark_500_test.dart` | `test/fixtures/benchmark_500_messages.json` | **آه** | نقل الـfixture |
| ٧ | `test/money_piastre_storage_test.dart` | كل ملف في `test/fixtures/` | مجلد مش أسماء | إضافة fixture بامتداد غريب بتدخل في اللفة |
| ٨ | `test/money_font_test.dart` | `assets/fonts/plex/IBMPlexSansArabic-*.ttf` | **آه** | إعادة تسمية ملف خط |
| ٩ | `test/checklist_finance_test.dart` | `android/app/src/main/AndroidManifest.xml` | **آه** | نقل المانيفست |
| ١٠ | `test/shot_helper.dart` | `test/$path` (خط الأساس) + بيكتب `test/failures/` | مسار مبني من الاسم | اللقطات بتتشال (قرار ٢١ ديسمبر) فالمسار يبقى مش موجود |
| ١١ | `test/tracks/ingest_a_screens_test.dart` | بيكتب `docs/ora-ingest-a/*.png` | مجلد | نقل مجلد الإثباتات |
| ١٢ | `test/tracks/data_reports_test.dart` | `systemTemp` | لأ | مابيكسرش — بيكتب في temp |

## اللي اتصلّح الليلة

`test/harness_theme_guard_test.dart` بقى مايعرفش أسماء:

- بيسأل سؤال سلوكي: الملف بيبني `ThemeData` بإيده؟ (`theme:`/`darkTheme:` أو
  `cardColor:` على **الكود** بعد شيل التعليقات والنصوص).
- الاستثناء بيتكتب **جوّه الملف**: `// harness-theme-exempt: السبب`. لو الملف
  اتسمى غيره أو اتنقل، الاستثناء بيفضل معاه.
- الاستثناء من غير سبب بيفشّل الحارس، والاستثناء اللي مابقاش له لزوم (الملف
  مابقاش بيبني ثيم) بيفشّل الحارس كمان — عشان القايمة ماتتقادمش في أي اتجاه.
- المسح بقى recursive: كان بيقرا `test/` بس من غير مجلدات، و`test/tracks/`
  فيه ٣٢ ملف كانوا مش مشمولين.

### اللي كان مكسور فعلًا

- الـallowlist كان فيه ٤ أسماء، **٣ منهم ملفاتهم اتمسحت** (`sheet_designs_capture_test.dart`،
  `subscriptions_capture_test.dart`، `logo_evidence_test.dart`)، ومفيش حاجة
  كانت بتشتكي من الاستثناءات الميتة.
- يوم ٢١ ديسمبر main بقى أحمر لأن الحارس كان بيعرف ملفين باسمهم القديم بعد ما
  اتنقلوا. الاسم كان هو العيب، مش الحارس.

### ليه اتنين مش ممكن يتصلّحوا بنفس الطريقة

- `no_personal_name_test`: «إيه اللي يعتبر اسم شخص» مش حاجة تتقاس من الكود.
  القايمة لازم تبقى قايمة، واللي ينفع يتعمل هو توسيع المسح لكل مكان فيه نص
  بيظهر للمستخدم (زي `android/app/src/main/res/values/strings.xml`)، مش
  استنتاج الأسماء.
- `app_info_test`: الربط بـ`CHANGELOG.md` مقصود — السجل هو مصدر رقم الإصدار،
  وده ارتباط بالمعنى مش بالاسم.
