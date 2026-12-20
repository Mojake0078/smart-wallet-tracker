# خط الأساس لجودة الكود — بند ٦١

تاريخ القياس: 2026-12-20 · الأساس: `main` عند `76d7198` · Flutter 3.50.3 (stable)

الأرقام كلها من تشغيل فعلي على نفس الأساس، مش تقدير. أوامر إعادة القياس تحت كل جدول.

> **تصحيح 2026-12-20.** النسخة الأولى من الوثيقة كانت مقاسة على `a44ebe1`، وكانت
> بتقول للقياس `flutter analyze --options analysis_options.strict.yaml`. الخيار ده
> **مش موجود** في Flutter 3.50.3 (بيرجع `Could not find an option named "--options"`)،
> والأرقام اتغيّرت بعد ما `6d1aebe` (إصلاح الأنواع) و`f63c156` و`ac93c36` و`270e24b`
> دخلوا main. كل الجداول تحت معادة القياس على `76d7198`.

## ١) التحليل: الحالي مقابل قواعد أشد

| الملف | إجمالي | info | warning | error |
| --- | --- | --- | --- | --- |
| `analysis_options.yaml` (الحالي) | 222 | 222 | 0 | 0 |
| `analysis_options.strict.yaml` (المقترح) | 245 | 245 | 0 | 0 |

```bash
# الحالي
flutter analyze lib/

# الأشد: مفيش خيار --options، فالقياس بيتم بتبديل الملف في نسخة من الريبو
git worktree add /tmp/measure origin/main
cp analysis_options.strict.yaml /tmp/measure/analysis_options.yaml
cd /tmp/measure && flutter pub get && flutter analyze lib/
```

### الـ٤ أخطاء والـ٤ تحذيرات — اتصلّحت

النسخة الأولى سجّلت ٤ أخطاء أنواع في مسارات الاستعادة
(`for_in_of_invalid_type` × ٢، `argument_type_not_assignable` × ٢) و٤ تحذيرات
`inference_failure_on_function_invocation`. الكوميت `6d1aebe` صلّحهم بثمانية أسطر
في `lib/main.dart` (أنواع صريحة بس، من غير تغيير سلوك)، وهو على main من ساعتها.
القياس فوق بيورّي **صفر error وصفر warning** على الملف الأشد.

### توزيع الـ245 info على main

| القاعدة | العدد |
| --- | --- |
| `deprecated_member_use` | 205 |
| `use_build_context_synchronously` | 10 |
| `no_adjacent_strings_in_list` | 10 |
| `avoid_slow_async_io` | 8 |
| `prefer_final_locals` | 4 |
| `prefer_const_declarations` | 2 |
| الباقي (واحد لكل قاعدة) | 6 |

جوه الـ205: **109** موضع `withOpacity`، و**77** استيراد `package:flutter/material.dart`
(Flutter 3.50.3 بقى يعلّمه deprecated لصالح `material_ui`)، و19 عضو deprecated تاني.
الفارق بين الحالي والأشد (222 ← 245) كله info من القواعد الإضافية: ١٠
`no_adjacent_strings_in_list`، ٨ `avoid_slow_async_io`، ٤ `prefer_final_locals`، وواحد
`avoid_dynamic_calls`.

## ٢) التكرار

```bash
python3 tool/duplication_report.py --min-lines 6
python3 tool/duplication_report.py --min-lines 10
```

| البلوك | السطور المكررة | نسبة السطور | مجموعات |
| --- | --- | --- | --- |
| ٦ سطور | 5,142 من 45,574 | 11.3% | 618 |
| ١٠ سطور | 1,228 من 45,574 | 2.7% | 144 |

بلوك ٦ سطور بيعدّ boilerplate الودجات (`),` و`child: Column(`)، فالمقياس اللي
بيتبني عليه هو **بلوك ١٠ سطور: 2.7%**.

أمثلة تكرار حقيقية مش boilerplate (من نفس التشغيل):
- أسماء الشهور العربية مكررة حرفياً في ٤ ملفات: `analytics_tools.dart:64`,
  `instalments.dart:266`, `month_compare.dart:14`, `statement_page.dart:50`.
- بلوك `@override` + بناء الشاشة مكرر بين `card_due_page.dart:388`,
  `gameya_page.dart:333`, `loans_page.dart:316`, `loans_page.dart:391`.
- سطر `final int hours = DateTime.now().timeZoneOffset.inHours;` مكرر في
  `income_reminders.dart:124`, `renewal_notifications.dart:104`, `recon_notifier.dart:63`,
  `reminders.dart:73`.

## ٣) الهدف المقترح

1. **صفر warning وصفر error تحت الملف الأشد** — بقى متحقق على main؛ المتبقي إن
   البوابة في CI تتحوّل للملف الأشد.
2. **التكرار (بلوك ١٠ سطور) ≤ 2.0%** — من 2.7%، يعني نقص ~٣٢٠ سطر مكرر على الأقل.
3. **`deprecated_member_use` ≤ 20** — 186 موضع (`withOpacity` ← `withValues`،
   و`material.dart` ← `material_ui`). التغيير ميكانيكي بس بيتلمس 186 موضع، فمحتاج
   موافقته قبل التنفيذ.
4. البوابة في CI تفضل `--no-fatal-infos` لحد ما ٢ و٣ يخلصوا.

## ٤) ملاحظة على `main.dart`

`lib/main.dart` 11,292 سطر وأكبر ملف في المشروع؛ تقسيمه بند ٥٦ ومحتاج قرار صاحب المشروع،
فمش ملموس هنا.
