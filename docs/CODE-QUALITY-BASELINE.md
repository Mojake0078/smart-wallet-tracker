# خط الأساس لجودة الكود — بند ٦١

تاريخ القياس: 2026-12-19 · الأساس: `main` عند `a44ebe1` · Flutter 3.50.3 / Dart 3.14.3

الأرقام كلها من تشغيل فعلي، مش تقدير. أوامر إعادة القياس تحت كل جدول.

## ١) التحليل: الحالي مقابل قواعد أشد

| الملف | إجمالي | info | warning | error |
| --- | --- | --- | --- | --- |
| `analysis_options.yaml` (الحالي) | 218 | 218 | 0 | 0 |
| `analysis_options.strict.yaml` (المقترح) | 248 | 240 | 4 | 4 |

```bash
# الحالي
flutter analyze lib/
# الأشد (خد نسخة من الملف الأول، أو شغّله باسم analysis_options.yaml في نسخة من الريبو)
cp analysis_options.strict.yaml /tmp/aos.yaml
flutter analyze lib/
```

### اللي القواعد الأشد طلّعته (وهو اللي يهم)

**٤ أخطاء حقيقية** — دي مش أسلوب، دي أنواع ضاعت في مكان بيتاخد فيه قرار:

| الموضع | الخطأ |
| --- | --- |
| `lib/main.dart:4039` | `for_in_of_invalid_type` — لوب على `dynamic` مش `Iterable` (جوه مسار الاستعادة) |
| `lib/main.dart:4085` | `for_in_of_invalid_type` — نفس الحالة في لوب تاني على الاستعادة |
| `lib/main.dart:10299` | `argument_type_not_assignable` — `dynamic` بيتبعت لمكان بيطلب `String` |
| `lib/main.dart:10497` | `argument_type_not_assignable` — نفس الحالة |

**٤ تحذيرات** `inference_failure_on_function_invocation`: استدعاءات `showDialog`
و`showModalBottomSheet` من غير نوع صريح (`lib/main.dart:6244, 6496, 6609, 6756`).

**زيادات info** (مش أخطاء): `no_adjacent_strings_in_list` 10، `avoid_slow_async_io` 8،
`prefer_final_locals` 3، `avoid_dynamic_calls` 1.

**الأغلبية الساحقة من الـ218 الحالية مش من القواعد:** 201 `deprecated_member_use`
كلها `withOpacity` (البديل `withValues`)، و10 `use_build_context_synchronously`،
و7 متفرقة.

## ٢) التكرار

```bash
python3 tool/duplication_report.py --min-lines 6
python3 tool/duplication_report.py --min-lines 10
```

| البلوك | السطور المكررة | نسبة السطور | مجموعات |
| --- | --- | --- | --- |
| ٦ سطور | 4,961 من 43,559 | 11.4% | 593 |
| ١٠ سطور | 1,149 من 43,559 | 2.6% | 138 |

بلوك ٦ سطور بيعدّ boilerplate الودجات (`),` و`child: Column(`)، فالمقياس اللي
بيتبني عليه هو **بلوك ١٠ سطور: 2.6%**.

أمثلة تكرار حقيقية مش boilerplate:
- أسماء الشهور العربية مكررة حرفياً في ٥ ملفات: `analytics_tools.dart:62`,
  `instalments.dart:264`, `month_compare.dart:12`, `transactions_page.dart:41`
  (ومعاها `lib/` خامسة في نفس المجموعة).
- بلوك `@override` + بناء الشاشة مكرر بين `card_due_page.dart`, `gameya_page.dart`,
  `loans_page.dart` (٦ نسخ).

## ٣) الهدف المقترح

1. **صفر warning وصفر error** تحت الملف الأشد — يبدأ بالـ٤ أخطاء بتاعة `main.dart`
   (مسارات الاستعادة تحديداً، لأن دي بيانات فلوس).
2. **التكرار (بلوك ١٠ سطور) ≤ 2.0%** — يعني نقص ٢٣٠ سطر مكرر على الأقل.
3. **`deprecated_member_use` (201) ≤ 20** — `withOpacity` ← `withValues`، تغيير
   ميكانيكي بس بيتلمس 201 موضع، فمحتاج موافقته قبل التنفيذ.
4. البوابة في CI تفضل `--no-fatal-infos` لحد ما ١ و٢ يخلصوا، وبعدها تتحول لـ
   `flutter analyze` عادي على الملف الأشد.

## ٤) ملاحظة على `main.dart`

الملف 11,055 سطر و49 من الـ218 info. تقسيمه بند ٥٦ ومحتاج قرار صاحب المشروع، فمش
ملموس هنا.
