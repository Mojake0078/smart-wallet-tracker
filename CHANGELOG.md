# Changelog

All notable changes to this app, newest first.

**How the version number works.** Every change below is classified: **major** is
a big change in shape or in how the app works, **minor** is a new feature or a
behaviour change, **patch** is a fix only. The version follows the highest class
present in that build: any major moves the first number, otherwise any minor
moves the middle one, otherwise only the last number moves. The name is the
version alone, `1.7.0`, with no build number in brackets. Android still needs an
integer `versionCode`, so it is computed from that name in
`android/app/build.gradle`: major × 1000000 + minor × 1000 + patch, which makes
1.7.0 → 1007000 and 1.7.1 → 1007001. The spacing is 1000 rather than 100 so a
long patch series (1.7.15, 1.7.99) can never collide with the next minor. It is
never typed in a second place, so the two cannot drift. Sections below that were published before this rule keep the name
they were published under.

Bullets marked **internal** are not user-facing and do not move the number.

The git tags were published before this rule existed and keep their old names;
each entry names its tag on the commits line.

**Every entry is written twice.** The Arabic block comes first, marked
`<!-- lang:ar -->`, then the English one, marked `<!-- lang:en -->`. The app
shows the block that matches its own language and falls back to the other block
when an entry has only one. Both blocks of an entry list the same sections in
the same order, so the screen numbers them the same way in either language.

## [2.1.2] - 2026-12-26

<!-- class: patch — تحذير قبل الاستعادة وإصلاحات داخلية، مفيش ميزة جديدة -->

<!-- lang:ar -->
### تحذير قبل استعادة نسخة JSON قديمة
- لو استعدت نسخة بصيغة قديمة، التطبيق بقى يقولك قبل ما يكمّل إن الصيغة دي مش بتحمل حقول التصنيف والمطابقة، وإن الحركات هترجع والحقول دي فاضية.
- الحقول المقصودة: قاعدة التصنيف، آخر أرقام الحساب، الطرف الآخر، المرجع، وكلمة المطابقة.
- الحوار بيعرض عدد الحركات في الملف وقايمة الحقول الناقصة، وفيه زرار «إلغاء» وزرار «أكمل الاستعادة». لو أكملت، الاستعادة بتعمل بالظبط زي الأول.
- التحذير بيطلع بس لو الصيغة فعلًا مش شايلة الحقول. النسخة اللي فيها الحقول — حتى لو قيمتها فاضية — مابتحذّرش، عشان التحذير يفضل معناه حقيقي.
- صيغة ZIP ومسار الاستعادة الحديث ما اتغيّرش، والحقول التانية كلها بترجع زي ما كانت.

### **internal** تحسينات داخلية
- **internal** تقسيم `lib/main.dart` على ست وحدات مستقلة: تحليل الرسائل، شرائح اللوحة، خدمة قاعدة البيانات، متابعة الإشعارات، حلقة التصنيفات، ودورة حياة الصندوق. الملف من ١١٬٣١٢ سطر لـ ٦٬٣٠٩، وكل مرحلة عدّت بوابة كاملة لوحدها.
- **internal** اختبار بيحرس إن المستمعين بيتلغوا عند dispose وإن البوّابة بتتقفل، عشان مستمع ميفضلش شغال على شاشة اتشالت.
- **internal** تهيئة التذكيرات في مكان واحد بدل تلات نسخ متطابقة.
- **internal** قياس أداء وذاكرة بـ٥٠٠٠ حركة: الإدخال ~٠٫٩ ثانية، التحميل ~٤٠ مللي، والذاكرة بتزيد ~٢٨ ميجا ومفيش تسريب مع التحميل المتكرر.
- **internal** تنسيق ميكانيكي موحّد بـ`dart format` لكل `lib/` و`test/`، من غير أي تغيير في السلوك.
- **internal** كاش حزم Robolectric بقى بيعتمد على وجود الحزم نفسها بدل علامة الكاش، والكاش بيتحفظ على الفرع الافتراضي عشان أي فرع جديد يسترجعه، فتنزيل Maven ما يوقعش البوابة.

<!-- lang:en -->
### A warning before restoring an old JSON backup
- Restoring an old-format backup now tells you, before it runs, that this format does not carry the categorisation and matching fields, so those transactions come back with those fields empty.
- The fields are: the category rule, the account tail, the counterparty, the reference, and the keyword word.
- The dialog shows how many transactions the file holds and lists the missing fields, with a "Cancel" button and a "Restore anyway" button. If you continue, the restore does exactly what it did before.
- The warning appears only when the format really does not carry the fields. A backup that has them — even with empty values — gets no warning, so the warning keeps meaning something.
- The ZIP format and the modern restore path are untouched, and every other field comes back as before.

### **internal** internal work
- **internal** `lib/main.dart` is split into six standalone units: message parsing, dashboard chips, the database service, notification tracking, the category ring, and inbox lifecycle. The file went from 11,312 lines to 6,309, and each phase passed a full gate on its own.
- **internal** A test now guards that listeners are cancelled on dispose and that the poller closes, so no listener stays alive on a disposed screen.
- **internal** Reminder initialisation lives in one place instead of three identical copies.
- **internal** A performance and memory measurement over 5,000 transactions: insert ~0.9s, load ~40ms, memory grows ~28MB with no leak across repeated loads.
- **internal** One mechanical `dart format` pass over `lib/` and `test/`, with no behaviour change.
- **internal** The Robolectric jar cache now keys on the jars being present rather than on the cache-hit flag, and the cache is saved on the default branch so any new branch restores it, keeping a Maven download from failing the gate.

## [2.1.1] - 2026-12-26

<!-- class: patch — إصلاح تنسيق مبلغ، مفيش ميزة جديدة -->

<!-- lang:ar -->
### تنسيق المبلغ في «رسايل اتشالت من الكلمات»
- المبلغ في القايمة بقى بيتنسّق بـ`formatMoney` زي باقي التطبيق: فواصل الآلاف و«ج.م» بالشكل الموحّد. كان `toStringAsFixed(2)`، فكان بيعرض `1234.50 ج.م` بدل `1,234.50 ج.م`.
- الرقم نفسه ما اتغيّرش: القايمة من الأول بتقرا المبلغ بالجنيه من الخزنة (`queryPounds`)، والتغيير في العرض بس.
- مفيش تغيير في منطق الفلوس ولا قراءة الرسايل ولا قاعدة البيانات.

<!-- lang:en -->
### Money formatting in "messages removed from keywords"
- The amount in the list is now formatted with `formatMoney`, like the rest of the app: thousands separators and the unified «ج.م» unit. It used `toStringAsFixed(2)`, so it showed `1234.50 ج.م` instead of `1,234.50 ج.م`.
- The figure itself is unchanged: the list already read the amount in pounds from the database (`queryPounds`); only the display changed.
- No change to money logic, message parsing, or the database.

## [2.1.0] - 2026-12-25

<!-- class: minor — ثيم رابع، يعني ميزة جديدة -->

<!-- lang:ar -->
### وحدة العملة في التحليلات وثيم فاتح بارد
- وحدة العملة في التحليلات بقت بنفس معالجة الأقساط: «ج.م» بحجم ٥٥٪ من حجم الرقم وبشفافية ٠٫٧٥، في ملخص الفترة وفي تفصيل التصنيفات وكارت التحليل. الأرقام نفسها ما اتغيّرتش — الوحدة بس هي اللي اتظبطت.
- كبسولة التاب النشط في الثيم الفاتح بقت أغمق: تباينها مع خلفية الشريط بقى 4.27:1 بدل 1.21:1، والأيقونة البيضا فوقها بتباين 4.34:1 — الحالة النشطة بقت تبان من غير الاعتماد على اللون لوحده. الغامق والكحلي زي ما هما.
- ثيم فاتح بارد جديد جنب الفاتح الدافئ: خلفية #F5F7FA زي ملف التصميم وسطوح بيضا، وبنفس باقي التوكنز. بقى في التطبيق أربعة ثيمات: فاتح دافئ، فاتح بارد، غامق تحليلي، وكحلي ليلي — وسويتش «الثيم الفاتح البارد» في الإعدادات.
- إشارة + على الدخل زي ما هي، عن قصد.
- مفيش تغيير في منطق الفلوس ولا قراءة الرسايل ولا قاعدة البيانات.

<!-- lang:en -->
### Analytics currency unit and a cool light theme
- The currency unit in Analytics now follows the instalments treatment: «ج.م» at 55% of the amount's size and 0.75 opacity, in the period summary, the category breakdown and the analysis card. The figures themselves are unchanged; only the unit was adjusted.
- The active tab capsule in the light theme is darker: 4.27:1 against the bar's background instead of 1.21:1, with a white icon on it at 4.34:1, so the active state no longer depends on colour alone. Dark and navy are unchanged.
- A new cool light theme beside the warm light one: a #F5F7FA background from the design file, white surfaces, and the same remaining tokens. The app now has four themes: warm light, cool light, analytical dark, and navy night, with a «الثيم الفاتح البارد» switch in Settings.
- The + sign on income is unchanged, by decision.
- No change to money logic, message parsing, or the database.

## [2.0.1] - 2026-12-24

<!-- lang:ar -->
### إصلاحات التصميم بعد مراجعة الشاشات
- شاشة الأقساط بقت بتاخد كل ألوانها من الثيم: كانت شايلة بالتة غامقة ثابتة، فكانت بتفضل غامقة حتى في الثيم الفاتح.
- زرار «إضافة حساب أو بطاقة بنكية» في الرئيسية: النص الأبيض على الأخضر الفاتح كان تباينه 2.54:1. لونه بقى من الثيم — أخضر الهوية #0B7C56 في الفاتح بتباين 7.05:1 — وشكل الزرار زي ما هو.
- السويتشات بقى ليهم شكل واحد في التلات ثيمات، والنوب (الدائرة) باين في الحالتين: كان في شاشات بتحطّ لون النوب بنفس لون التراك، فكان بيختفي في الغامق والكحلي.
- آخر صف في الإعدادات بيطلع كامل فوق شريط التبويبات: مسافة الـscroll السفلية بقت من نفس ارتفاع الشريط + مسافة تنفّس.
- مؤشر التاب النشط بقى شكل واحد للرئيسية والتحليلات والإعدادات: كبسولة بلون الهوية حوالين نفس الأيقونة الخطية، بدل أيقونة ممتلئة كانت بتطلع في مربع في «التحليلات».
- «باقي 8 يوم» بقت «باقي 8 أيام» — جمع صحيح من ٣ لـ١٠.
- مفيش تغيير في منطق الفلوس ولا قراءة الرسايل ولا قاعدة البيانات.

<!-- lang:en -->
### Design fixes from the screen review
- The instalments screen now takes every colour from the theme: it carried a fixed dark palette, so it stayed dark even in the light theme.
- The home «إضافة حساب أو بطاقة بنكية» button: white on the light green measured 2.54:1. It now takes its colours from the theme — the identity green #0B7C56 in the light theme, 7.05:1 — and the button itself is unchanged.
- Switches look the same in all three themes, and the knob stays visible in both states: some screens coloured the knob with the track colour, so it disappeared in the dark and navy themes.
- The last row in Settings now clears the tab bar: the list's bottom scroll space comes from the bar's own height plus breathing room.
- The active tab indicator is one shape for Home, Analytics and Settings: a brand-tinted capsule around the same outline icon, instead of a filled icon that rendered inside a box for Analytics.
- «باقي 8 يوم» is now «باقي 8 أيام» — the correct plural for 3 to 10.
- No change to money logic, message parsing, or the database.

## [2.0.0] - 2026-12-23

<!-- lang:ar -->
### تصميم شامل بثلاثة ثيمات
- نظام تصميم واحد بثلاثة ثيمات: فاتح دافئ عاجي، غامق تحليلي، وكحلي ليلي. نفس المكونات والمسافات والزوايا في التلاتة، واللون بس اللي يتغير.
- الرئيسية: «تقدر تصرف النهاردة» بقت بطاقة بطل خضرا عميقة برقم أكبر، وإجمالي الرصيد بيتبع ألوان الثيم المختار.
- الإعدادات بتبدأ ببطاقة «بياناتك على موبايلك بس»، وشاشة المراجعة بتقول صراحة «مش هنحفظ حاجة قبل تأكيدك».
- درجتا نص أغمق في الثيم الفاتح للأخضر والدهبي عشان الأرقام والأيقونات تتقري بوضوح (تباين فوق 4.5:1).
- مفيش تغيير في منطق الفلوس ولا قراءة الرسايل ولا قاعدة البيانات.

<!-- lang:en -->
### A comprehensive design in three themes
- One design system with three themes: warm ivory light, analytical dark, and navy night. The same components, spacing and radii in all three; only the colour changes.
- Home: «تقدر تصرف النهاردة» is now a deep-green hero card with a larger figure, and the total balance follows the chosen theme.
- Settings opens with a «بياناتك على موبايلك بس» card, and the review screen states plainly that nothing is saved before you confirm.
- Darker green and gold text shades in the light theme so figures and icons stay readable (contrast above 4.5:1).
- No change to money logic, message parsing, or the database.

## [1.18.0] - 2026-12-23

<!-- lang:ar -->
### التذكيرات بتتظبط على المنطقة الزمنية الصح
- التذكيرات بقت بتتهيّأ على الأجهزة اللي توقيتها UTC. قبل كده كانت بتفشل في كل تشغيل وبتسيب سطر في السجل، والتطبيق بيكمّل كأنه تمام.
- التطبيق بقى ياخد معرّف المنطقة الزمنية من الجهاز نفسه، فالتوقيت الصيفي بيتحسب صح، والمناطق اللي فرقها نص ساعة (زي الهند +5:30 ونيبال +5:45) مابقاش التذكير بيتحفظ فيها على الساعة الغلط.
- لو الجهاز ماعطاش معرّف منطقة معروف، الرجوع بقى لإزاحة الساعة الكاملة بس؛ ولو الإزاحة كسرية بيتسجل تحذير واضح بدل ما التذكير يتجدول في ساعة غلط من غير ما حد يعرف.
- **internal**: حارس الثيم بقى بيمشي على `test/` بالكامل (٣٩ ملف زيادة)، وبيمسك أي ملف بيبني `ThemeData` لوحده؛ والاستثناء بقى بعلامة جوه الملف ومعاها سببها. و`docs/tree-guards.md` بيعدّد الحراس اللي بتقرا الشجرة (١٢).
- **internal**: اختبارات جديدة: ١٣ حالة للمنطقة الزمنية، ٤ لسويتش الثيم بالسلوك، ٢ لحارس الثيم.
- **internal**: رفع اللوجات في البوابة بقى بيتخطّى لما الإيميوليتر يكون متخطّي، فمابقاش الرن بيفشل على خطوة مالهاش لازمة.

<!-- lang:en -->
### Reminders land in the right time zone
- Reminders now set up on devices whose time zone is UTC. Before this they failed on every run and left a line in the log while the app carried on as if all was well.
- The app takes the time zone identifier from the device itself, so daylight saving is respected and half-hour zones (India +5:30, Nepal +5:45) no longer save a reminder at the wrong hour.
- When the device gives no known zone identifier, the fallback is a whole-hour offset only; a fractional offset now writes a clear warning instead of scheduling at a wrong hour in silence.
- **internal**: the theme guard now walks all of `test/` (39 more files) and catches any file that builds its own `ThemeData`; an exemption is an in-file marker with its reason. `docs/tree-guards.md` lists the twelve tree-reading guards.
- **internal**: new tests: 13 for the time zone, 4 for the dark switch by behaviour, 2 for the theme guard.
- **internal**: the gate now skips the logs upload when the emulator was skipped, so a run no longer fails on a step with nothing to do.

## [1.17.2] - 2026-12-20

<!-- lang:ar -->
### بوابة اللقطات بقت صارمة
- فحص اللقطات المرجعية بقى يقارن الصور بدل ما يكتبها، فمافيش تغيير في الشكل بيعدّي من غير ما حد يشوفه. التطبيق نفسه زي 1.17.1.

<!-- lang:en -->
### A stricter screenshot gate
- The screenshot check now compares against the reference image instead of rewriting it, so no visual change can pass unseen. The app itself is unchanged from 1.17.1.

## [1.17.1] - 2026-12-20

<!-- lang:ar -->
### قراءة متسلسلة في كشف الحساب والتقارير
- عدد الحركات في كشف الحساب بقى يطابق الصفوف اللي بتتعرض حتى لو الاستيراد شغال في نفس اللحظة (كان بيطلع «٥ من ٢٠٥»).
- التقرير الشهري والتحليلات وأرقام الودجت بقوا بيقروا بعد ما الكتابة اللي في الطابور تخلص، مش في نصها.

<!-- lang:en -->
### Serialized reads in the statement and reports
- The statement's transaction count now matches the rows on screen even while an import is running (it used to show "5 of 205").
- The monthly report, analytics and widget figures now read after the queued write finishes instead of in the middle of it.

## [1.17.0] - 2026-12-19

<!-- lang:ar -->
### بداية الفترة في كشف الحساب
- كشف الحساب بقى فيه اختيار لبداية الفترة: أول الشهر الميلادي (الافتراضي)، أو يوم المرتب اللي كتبته في الإعدادات.
- لما تختار يوم المرتب، الفترة بتبقى من يوم المرتب لليوم اللي قبله في الشهر اللي بعده (مثال: ٢٥ ديسمبر ← ٢٤ يناير)، والشاشة بتكتب الفترة صريحة تحت اسم الشهر.
- لو يوم المرتب ١ أو مش محدد، الاختيار مابيظهرش أصلاً لأن مفيش فرق.
- باقي التطبيق زي ما هو: «تصرف النهاردة» والتحليلات وأي حساب شهري بيفضلوا على الشهر الميلادي.

<!-- lang:en -->
### Period start in the statement
- The statement screen now has a period-start choice: the calendar month (default), or the payday you set in settings.
- With the payday chosen, the period runs from the payday to the day before it in the next month (for example 25 December to 24 January), and the screen writes the period out under the month name.
- If the payday is 1 or not set, the choice does not appear at all because there is no difference.
- The rest of the app is unchanged: "spent today", analytics and every monthly figure stay on the calendar month.

## [1.16.0] - 2026-12-19

<!-- lang:ar -->
### كشف حساب لحساب واحد
- شاشة كشف حساب لحساب واحد: حركات الحساب كلها في مكان واحد بدل ما تدوّر عليها في «كل العمليات».

### سجّل مصروف بالكلام
- تقدر تقول «صرفت ٤٥ جنيه بنزين» أو تكتبها، والتطبيق يقراها ويجهّز الإدخال، وبيتأكد منك قبل ما يتسجّل.
- قراءة الجمل والفواتير بتشتغل على الجهاز من غير إنترنت، وفيه حد شهري لعدد مرات التسجيل بالصوت.

### النسخ الاحتياطي
- النسخة الاحتياطية بقت بنسخة 2.0.0 وبتشيل كل الجداول وكل أعمدة الحركات، فالاستعادة بترجّع كل حاجة مش جزء منها.

### الإدخال من غير إنترنت
- الإدخال بيتسجل على الجهاز دايمًا، ومابقاش بيتشال بعد ٧ أيام. اللي بتكتبه وانت أوفلاين بيفضل موجود، ويترفع مرة واحدة لما النت يرجع، ومابيتكررش لو الرفع اتعاد.

### الاستعادة والأقساط
- استعادة حركة لحساب مش موجود بقت تدخل «من غير حساب» بدل ما توقف الاستعادة كلها.
- تقدر تسجّل قسط من غير ما تعمل خطة أقساط الأول.

### إشارة المبلغ
- الإشارة السالبة بقت قدام المبلغ في كل الشاشات، والصفر مابيتكتبش بإشارة.

<!-- lang:en -->
### Statement for one account
- A statement screen for a single account: that account's transactions in one place instead of hunting through "All transactions".

### Adding an expense by speaking
- Say "I spent 45 pounds on petrol" or type it, and the app reads it and prepares the entry, asking you to confirm before it is saved.
- Sentence and receipt reading run on the device with no internet, and there is a monthly limit on voice entries.

### Backup
- A backup is now version 2.0.0 and carries every table and every transaction column, so a restore brings back everything rather than part of it.

### Writing with no internet
- An entry is always saved on the device and is no longer dropped after 7 days. What you write offline stays, uploads once when the connection returns, and is not duplicated when an upload is retried.

### Restore and instalments
- Restoring a transaction for a missing account now lands in "no account" instead of stopping the whole restore.
- You can record an instalment without creating a plan first.

### Amount sign
- The minus sign now sits before the amount on every screen, and zero is never written with a sign.

## [1.15.1] - 2026-12-18

<!-- lang:ar -->
### الرسايل الإعلانية
- الرسالة اللي فيها عرض — نسبة خصم، أو «بحد أقصى»، أو كلمة عرض — مابقتش تدخل كحركة ولا تقعد في قايمة المراجعة. بتتسجّل كنسخة مرفوضة وخلاص.

### إشعارات المحافظ
- إشعارات محافظ فودافون كاش واتصالات كاش وأورنج كاش بقت بتتقرا بشرط واحد: لازم يكون فيه مبلغ مكتوب. الإشعار اللي مالوش مبلغ، أو اللي فيه نسبة خصم بس، مابيتقراش، فالفواتير والعروض مابتدخلش حركات.

<!-- lang:en -->
### Promotional messages
- A message that is an offer — a discount percentage, "up to", or offer wording — no longer becomes a transaction and no longer sits in the review queue. It is kept as a rejected copy.

### Wallet notifications
- Notifications from the Vodafone, Etisalat and Orange wallets are now read only when they carry an amount. A notification with no amount, or only a discount percentage, is not read, so bills and offers do not arrive as transactions.

## [1.15.0] - 2026-12-18

<!-- lang:ar -->
### مسارات التطبيق في الإعدادات
- أربع شاشات من مسارات التطبيق بقت بتفتح من صفوف في آخر الإعدادات، كل صف بعنوانه ووصفه:
  - «استقبال المدخلات»: إضافة حركة، استيراد كشف حساب، الإدخالات المنتظرة.
  - «الفهم والتحليل»: أعلى من المعتاد، تحليلات الفترة، قفل اليوم، رسائل من مصدر مجهول.
  - «التقارير والبيانات»: تقارير PDF وإكسل، جرد الحساب، دليل البنوك والمحافظ، تصدير البيانات.
  - «الالتزامات والأشخاص»: علّم مدفوع، مواعيد سداد الكروت، الجمعية، السلف، تقسيم فاتورة.
- الضغط على الصف بيفتح شاشته، والرجوع بيرجّعك للإعدادات زي أي شاشة تانية.
- **internal**: اختبار بيتأكد إن كل مسار مسجّل بيفتح من الإعدادات، ولقطات الجهاز للشاشات الأربعة.

<!-- lang:en -->
### App tracks in Settings
- Four app-track screens now open from rows at the end of Settings, each with its own title and summary:
  - Ingest: add a transaction, import a statement, pending entries.
  - Insight: above your usual, period analysis, day close, messages from an unknown source.
  - Data: PDF and Excel reports, account reconciliation, the banks and wallets guide, data export.
  - Obligations and people: mark paid, card due dates, the savings circle, loans, split a bill.
- Tapping a row opens its screen, and back returns you to Settings like any other screen.
- **internal**: a test that every registered track opens from Settings, and the device shots of the four screens.

## [1.14.0] - 2026-12-18

<!-- lang:ar -->
### الثيم الكحلي
- ثيم كحلي جديد بألوان الهوية، بيتفعّل من الإعدادات ← المظهر، وبيفضل ثابت بعد أي تحديث للبيانات.

### التايم لاين في العمليات
- قايمة العمليات بقت بتوصل المعاملات بخط ونقطة لكل صف، فتتقرا كسلسلة مش صفوف متفرقة.
- شارة «فخم» على الصفوف اللي بتستحقها من بيانات الميزانيات.

### النصوص والأرقام
- صيغ المعدود اتصححت في كل الشاشات: «١ معاملة»، «٢ معاملتان»، «٣-١٠ معاملات»، «١١+ معاملة».
- أسماء المحافظ والأسماء اللاتينية بتصغر بدل ما تتقص على الشاشات الضيقة (٣٢٠).

### الفلوس
- الأرقام بقت بتتحفظ بالقرش (عدد صحيح) بدل الجنيه العشري، فالمجاميع مابتفقدش قرش في التقريب، والملفات القديمة بتتحوّل عند الفتح.

<!-- lang:en -->
### The navy theme
- A new navy theme in the brand colours, switched on from Settings, Appearance, and it stays put after data updates.

### The timeline in the transactions list
- The transactions list now joins its rows with a line and a dot per row, so it reads as a sequence rather than separate rows.
- A «luxury» badge on the rows that earn it from the budgets data.

### Words and numbers
- The plural forms are fixed across the app: one transaction, two, three to ten, eleven and more.
- Wallet names and Latin names shrink instead of being clipped on narrow screens (320).

### Money
- Amounts are stored as integer piastres instead of decimal pounds, so totals lose nothing to rounding, and older files convert when they are opened.

## [1.13.0] - 2026-12-17

<!-- lang:ar -->
### مركز واحد للإدخال والمراجعة
- في الإعدادات بقى فيه مركز واحد: إضافة معاملة يدويًا، استيراد كشف حساب، وقايمة مراجعة للمعاملات اللي محتاجة قرار منك.

### التقارير والبيانات
- تقارير PDF وإكسل لفترة تختارها.
- «جرد الحساب» لمطابقة اللي عندك على الحسابات.
- دليل البنوك والمحافظ.
- تصدير البيانات CSV و XLSX.

### مصروفي النهاردة
- كارت «تقدر تصرف النهاردة» على الرئيسية، وتوقّع آخر الشهر، ومسار الرصيد ٤٥ يوم.
- يوم المرتب بيتحدد من رسايل المرتب اللي عندك، والتنبيه قبل يوم الراتب.

### الدخل المتكرر
- المرتب والإيجار وأي دخل بيتكرر بيتسجلوا كدخل متكرر، وبتوصلك تنبيهات قبل ميعادهم.

### نظرة على الفترة
- المعاملات المعلّقة، وإغلاق اليوم، والحاجات غير المعتادة في الفترة اللي تختارها.

### الالتزامات
- مستحقات الكروت، والأقساط، والجمعيات في مكان واحد.

### ويدجت الرئيسية والإضافة السريعة
- ويدجت على شاشة التليفون بملخص الشهر، وويدجت إضافة سريعة تسجّل معاملة من غير ما تفتح التطبيق.

<!-- lang:en -->
### One place to add and review
- Settings now has one hub: add a transaction by hand, import a statement, and a review queue for the transactions that need a decision from you.

### Reports and data
- PDF and Excel reports for a period you choose.
- Account inventory, to reconcile what you have against your accounts.
- A bank and wallet directory.
- CSV and XLSX export of your data.

### What you can spend today
- A «what you can spend today» card on the home screen, an end-of-month projection, and a 45-day balance path.
- Payday is read from the salary messages you already have, and you get a reminder before it.

### Recurring income
- Salary, rent and any income that repeats are recorded as recurring income, with reminders before each date.

### A view of the period
- Pending transactions, the day's close, and the unusual ones for the period you pick.

### Obligations
- Card dues, instalments and gameyas in one place.

### Home and quick-add widgets
- A home-screen widget with the month's summary, and a quick-add widget that records a transaction without opening the app.

## [1.12.0] - 2026-12-17

<!-- lang:ar -->
### شاشة «كل العمليات»
- شاشة واحدة لكل اللي اتسجل: بحث بالاسم أو الفئة أو المبلغ، وفلاتر أساسية وفرعية، والمعاملات متجمّعة تحت يومها بأسماء الأيام بالعربي.
- البحث والفلاتر بيشتغلوا على كل اللي متخزّن، مش على الصفحة اللي على الشاشة، والإجمالي اللي فوق بيعدّ اللي الفلتر لاقاه كله حتى اللي لسه ما اتحمّلش. و«حمّل معاملات أقدم» بتجيب اللي قبله من غير ما تكرّر حاجة.
- تحويل إنستاباي ورسومه بيتعرضوا في بطاقة واحدة لما الدليل يبان: وقت قريب، ومبلغ الرسوم في حدود المعقول، وحساب واحد لو الاتنين مكتوب عليهم حساب. لو الدليل مش كفاية، كل صف بيفضل لوحده.

<!-- lang:en -->
### The all-transactions screen
- One screen for everything stored: search by merchant, category or amount, primary and secondary filters, and transactions grouped under their day with the weekday named in Arabic.
- Search and filters run over the whole stored set, not the page that happens to be on screen, and the total at the top counts everything the filter matches, including rows not loaded yet. «حمّل معاملات أقدم» fetches what came before without repeating anything.
- An InstaPay transfer and its fee show as one card when the evidence is there: close in time, a fee within reason, and the same account when both rows name one. When the evidence is not enough, each row stays on its own.

## [1.11.1] - 2026-12-17

<!-- lang:ar -->
### أرقام الحساب المقنّعة
- الحساب المكتوب بالقناع بقى بيتطابق بآخر أربع خانات من رقمه زي ما هو، والقناع بيتكتب X: «878XXX86XXX07» بقت «XX07». رسالة تحويل داخلة على الحساب ده بتنزل على الحساب بدل ما تقعد من غير حساب.

### قواعد التصنيف
- الصفوف اللي عنوانها نوع عملية («خصم من الحساب»، «إيداع») مابقتش بتتعلّم قاعدة، ومكتوب تحتها: «مش هتتعلم قاعدة من الصف ده: «خصم من الحساب» نوع عملية، مش اسم متجر. التصنيف هيتحفظ على المعاملة دي بس.» والحفظ من قايمة المراجعة بقى بيكتب القاعدة مع الصف في نفس الخطوة.

<!-- lang:en -->
### Masked account numbers
- An account written with a mask now matches by the last four characters of its number as they are, with the X kept: «878XXX86XXX07» is «XX07». An inward remittance to that account reaches the account instead of staying unassigned.

### Category rules
- Rows whose title is an operation type («خصم من الحساب», «إيداع») no longer teach a rule, and the row says so: the category is saved for that transaction only. Saving from the review queue now writes the rule together with the row, in the same step.

## [1.11.0] - 2026-12-16

<!-- lang:ar -->
### الثيم والخط
- الخط بقى IBM Plex Sans Arabic في التطبيق كله، وألكسندريا اتشالت خلاص.
- ألوان الكارت والحبر اتظبطت على بعض، فالنص باين على الكارت في الوضع الفاتح والغامق.

### اسمك
- أول فتح بيسأل اسمك مرة واحدة، والتحية على الرئيسية بقت بالاسم.
- الاسم بيتخزن في التطبيق، وتقدر تغيّره من الإعدادات.

### التقرير الشهري
- صفحة تقرير شهري: إجمالي الدخل والمصروف، وأكبر فئات الصرف، ومقارنة بالشهر اللي فات.
- زرارين مشاركة، وبيشاركوا بكلام الكارت نفسه.

### النسخة الاحتياطية التلقائية
- نسخة أسبوعية لملف على تليفونك في مجلد التنزيلات، والملف بيتكتب بره التطبيق، فالنسخة بتتعمل من غير ما تفتحه.
- سويتش تشغيل وإيقاف، وتحت السويتش «آخر نسخة» بتاريخها والموعد الجاي.
- «نسخة الآن» لو عايز نسخة على طول من غير ما تستنى الموعد.
- النسخة التلقائية متاحة من أندرويد ١٠ وأحدث. على أندرويد ٩ وأقدم النسخة التلقائية مش متاحة، والصف بيقول كده صريح بدل ما يدّيك سويتش بيفشل.
- الفحص بيتعمل بعد قراءات أول ما التطبيق يفتح، مش في وسطها.

### الرصيد بعد الاسترجاع
- الاسترجاع مابقاش يلمس رصيد الحسابات الموجودة: الحركات بترجع زي الأول، والرصيد اللي ظابطه بنفسك بيفضل زي ما هو.

### سجل التغييرات بلغتين
- سجل التغييرات بقى بلغتين: العربي من اليمين والإنجليزي من الشمال، والشاشة بتختار بلغة الواجهة.
- أقسام Internal وKnown limit القديمة مابقتش توصل لشاشة «الجديد في هذا الإصدار».

- **internal** رقم النسخة في `pubspec.yaml` بقى 1.11.0 (1011000).
- **internal** اللقطات المرجعية اتولّدت من جديد على Flutter 3.50.3 مع الثيم الجديد، وبساعة مثبّتة.
- **internal** الاختبارات بتستنى قراءات قاعدة البيانات الحقيقية قبل ما تقفل الشجرة.
- **internal** أرقام سجل 1.9.0 بتتقارن بالعينة نفسها في اختبار، فأي جملة غلط بتمسك.
- **internal** قايمة الكلمات اتضافت لمميزات وصفحات README، بالعربي والإنجليزي.
- **internal** تعليقات قديمة اتصلحت، منها تعليق خط المبالغ اللي كان لسه بيقول ألكسندريا.

<!-- lang:en -->
### Theme and font
- The font is IBM Plex Sans Arabic across the app, and Alexandria is gone.
- Card colours and ink were tuned to each other, so text reads on the card in both light and dark.

### Your name
- The first launch asks your name once, and the greeting on the home screen uses it.
- The name is stored in the app and you can change it from Settings.

### Monthly report
- A monthly report page: total income and spending, your biggest spending categories, and a comparison with the previous month.
- Two share buttons, and they share in the card's own wording.

### Automatic backup
- A weekly backup file on your phone in the Downloads folder, written outside the app, so the backup runs without you opening it.
- An on/off switch, and under it a «آخر نسخة» line with the date and the next scheduled run.
- «نسخة الآن» when you want a copy right away instead of waiting for the scheduled run.
- Automatic backup is available on Android 10 and newer. On Android 9 and older automatic backup is not available, and the row says so plainly instead of offering a switch that fails.
- The check runs after the reads the app does at launch, not in the middle of them.

### Balance after restore
- Restore no longer touches the balances of existing accounts: the transactions come back, and a balance you set yourself stays as it was.

### Changelog in two languages
- The changelog is written twice: Arabic right to left and English left to right, and the screen picks the block that matches the app language.
- The old Internal and Known limit sections no longer reach the «الجديد في هذا الإصدار» screen.

- **internal** The version in `pubspec.yaml` is 1.11.0 (1011000).
- **internal** The reference goldens were regenerated on Flutter 3.50.3 with the new theme and a pinned clock.
- **internal** The tests wait for the real database reads before the tree closes.
- **internal** The 1.9.0 numbers are compared against the same sample in a test, so a wrong sentence is caught.
- **internal** The keyword list was added to the README features and screens, in Arabic and English.
- **internal** Old comments were fixed, including the money-font comment that still named Alexandria.

## [1.10.0] - 2026-12-15

<!-- lang:ar -->
### سجل التغييرات
- الرقم اتحرك لـ١.١٠.٠ مش ١.٩.١: ده تغيير في شكل شاشة سجل التغييرات نفسها (أقسام مرقّمة، خطوط فاصلة، مسافات، واتجاه كل سطر)، والقاعدة إن الشكل الجديد بيتحرك بيه الرقم الأوسط.
- سجل التغييرات بقى أقسام مرقّمة: كل تغيير برقم وعنوان واضح، وتحته نقاط قصيرة.
- خط فاصل ومسافة بين الأقسام، والنسخة على اليمين وتاريخها على الشمال.
- البند العربي بيتكتب من اليمين والإنجليزي من الشمال، فالنص الإنجليزي مابقاش يتقلب.
- الأرقام اللي في سجل 1.9.0 اتظبطت على اللي الكود بيعمله فعلاً، والـ٥٠٠ رسالة مكتوبة إنها عينة اختبار.

<!-- lang:en -->
### Changelog screen
- The number moved to 1.10.0, not 1.9.1: the changelog screen itself changed shape (numbered sections, dividers, spacing, and the direction of each line), and a new shape is what moves the middle number.
- The changelog is now numbered sections: every change has a number and a clear title, with short points underneath.
- A divider and a gap between sections, the version on the right and its date on the left.
- An Arabic point reads right to left and an English one left to right, so English text no longer flips.
- The numbers in the 1.9.0 entry were corrected to what the code actually does, and the 500 messages are now described as a sample run.

## [1.9.0] - 2026-12-15

<!-- lang:ar -->
### قايمة الكلمات
- ٨٣ كلمة عربي وإنجليزي في خمس مجموعات.
- دخل ٢٩، مصروف ٢٣، «مش فلوس» ٩، «ما تمتش» ٦، وشرطية للرصيد والعروض ١٦.
- الشرطية بتلغي الرسالة بس لما ميكونش فيها حركة.
- كلمتك أقوى من الجاهزة، والأطول أقوى من الأقصر.
- الكلمة ما بتنشئش حساب: لو الحساب مش موجود أو اتقفل، الحركة بتتسجل من غير حساب وبتظهر في «معاملات من غير حساب».

### شاشة الكلمات في الإعدادات
- كل كلمة ومعناها والحساب اللي بتروح عليه.
- تضيف كلمة من عندك، وتشيل كلمة من عندك، وتغيّر معنى كلمة جاهزة بإنك تضيفها بمعناك.
- شيل كلمة مابيمسحش أي معاملة: الحركات اللي اتقبلت بيها بتفضل بمبالغها، وبتظهر في «رسايل اتشالت من الكلمات» تحت القايمة.

### شحن المحفظة
- لو الحساب اللي الفلوس خرجت منه والمحفظة الاتنين عندك: الحركة واحدة بين حسابين.
- ناقص من اللي خرجت منه، وزايد في المحفظة.
- ومش داخلة في المصروف.
- لو المحفظة مش مسجّلة كحساب: بتتسجل مصروف على الكارت زي ما هي.

### قايمة المراجعة
- الرسالة اللي كلمة من القايمة بتقول إنها مش فلوس (كود تحقق، إعلان، عملية مرفوضة، إشعار رصيد) مابقتش تدخل القايمة أصلاً.
- اللي بيفضل فيها: الرسالة اللي مالهاش كلمة ولسه ممكن تكون فلوس.
- على عينة اختبار من ٥٠٠ رسالة: ٤٤٢ اتسجلت، ٥٨ اترمت، و٣ بس فضلوا في المراجعة.
- الـ٣ دول إعلانات كاش باك مالهاش كلمة في القايمة، فبقت في المراجعة بدل ما تبقى مصروف.
- الـ٥٨: ٣٤ كود تحقق، ١٢ مرفوضة، ٩ إعلانات، ٣ رصيد.
- **internal** الـ٥٠٠ رسالة وهارنس التشغيل في `test/fixtures/benchmark_500_messages.json` و`test/benchmark_500_test.dart`، عشان الأرقام دي تبقى قابلة للتكرار في أي رن.

<!-- lang:en -->
### Keyword list
- 83 Arabic and English words in five groups.
- 29 income, 23 expense, 9 «not money», 6 «did not go through», and 16 conditional words for balances and offers.
- A conditional word drops the message only when it carries no movement.
- Your own word beats a built-in one, and the longer word beats the shorter.
- A word never creates an account: if the account is missing or closed, the movement is recorded with no account and appears in «معاملات من غير حساب».

### The keywords screen in Settings
- Every word, its meaning, and the account it goes to.
- You add a word of your own, remove one of your own, and change a built-in word's meaning by adding it with yours.
- Removing a word deletes no transaction: the movements it accepted keep their amounts and appear under «رسايل اتشالت من الكلمات» below the list.

### Wallet top-up
- When the account the money left and the wallet are both yours, the movement is one movement between two accounts.
- Down in the account it left, up in the wallet.
- And it is not counted as spending.
- When the wallet is not recorded as an account, the charge is recorded on the card as it came.

### Review queue
- A message a word in the list calls not money (a verification code, an advert, a declined operation, a balance notice) no longer enters the queue at all.
- What stays in it: the message with no matching word that could still be money.
- On a test sample of 500 messages: 442 were recorded, 58 were dropped, and only 3 stayed in review.
- Those 3 are cashback adverts with no word in the list, so they went to review instead of becoming spending.
- The 58: 34 verification codes, 12 declined, 9 adverts, 3 balance notices.
- **internal** The 500 messages and the runner live in `test/fixtures/benchmark_500_messages.json` and `test/benchmark_500_test.dart`, so these numbers can be reproduced in any run.
## [1.8.0] - 2026-12-14

<!-- lang:ar -->
- شاشة إضافة الحساب بقت خمسة أنواع بدل اختيار واحد، وأكواد البنوك في المنتقي جاية من سجل البنك المركزي.
- الكارت: خانة «الرصيد» (اللي عليه) وخانة «الحد الائتماني» لوحدها، و«المتاح» بيتحسب على الشاشة (الحد − الرصيد) ومابيتخزنش. الاستيراد بيكتب مديونية = الحد − المتاح لما الحد يكون معروف، ومن غير حد الرصيد بيفضل زي ما هو والكارت بيتعلّم إنه محتاج حده.
- كتابات الحساب (آخر أربعة أرقام) بقت أكتر من واحدة، في جدول `account_tails` (نسخة القاعدة ١٥ → ١٦) بتعبئة من `last4`: بتتوحّد قبل الحفظ، المطابقة بتستخدمها كلها، وأي كتابة كتبها صاحب الحساب مقبولة، وبتنتقل مع الحساب لما أرقامه تتغيّر.
- الكارت اللي مالهوش حد ائتماني بيعرض «حدد الحد الائتماني» فوق الكارت، والضغط بيفتح شيت التعديل على خانة الحد، والسطر بيختفي أول ما الحد يتسجل.
- الرقم على الكارت مابقاش مسمّى «الحد الائتماني المتاح»: العمود اللي بيتخزن هو المديونية، فالعنوان بقى «المستحق على الكارت» والحد المسجّل في سطر لوحده تحته. وخانة الرصيد في شيت التعديل بقت تقول اللي بتخزنه بس: «الرصيد»، وسطر «اللي على الكارت دلوقتي — المديونية» للكارت.
- كتابات الحساب في شيت التعديل زي شيت الإضافة، وأي كتابة تتشال رسايلها بتفضل على الحساب ورسالة الحفظ بتقول عددها.
- المحفظة بقت بتتعرف برقمها: الشيت بياخد الرقم كامل والمطابقة بتقراه موحّد، والرقم اللي بيتكتب بيتحفظ بآخر أربع خانات، وترقية ١٦ بتصلّح الذيل اللي كان متقطع من قدامه.
- خانة آخر أرقام الحساب: المثال بقى واحد جوه الخانة بخط باهت ومابيتحفظش، مش مكتوب مرتين في العنوان وفي القيمة.
- قايمة المراجعة: رسالة بتطابق أكتر من حساب بتتعرض باختيار متعدد، وجنب كل حساب اللي هيحصل له، وتحذير إن اختيار اتنين معناه إن المبلغ هيتحسب مرتين.
- شاشة «الجديد في هذا الإصدار»: بتظهر مرة واحدة أول فتحة بعد ما النسخة تتغيّر، وبتتفتح في أي وقت من الإعدادات ← عن التطبيق، وسجل التغييرات جوه التطبيق بقى بيتقرا من `CHANGELOG.md` نفسه وقت الفتح، فالشاشة والسجل والملف نص واحد.
- التحليلات بفترة تختارها: اليوم، أمس، هذا الأسبوع، الأسبوع الماضي، هذا الشهر، الشهر الماضي. الهيدر والحلقة والترتيب بيتبعوا الفترة، وقايمة الفترات بتقول صافي كل واحدة، وأول الأسبوع السبت. مقارنة الشهور فضلت شهرية وبعنوان وسطر بيقولوا كده.
- قسم «الالتزامات والرصيد» تحت كارت الميزانيات: الفواتير والاشتراكات في قايمة واحدة، توقع رصيدك مبني على أرصدة حساباتك ومتوسط صرفك الفعلي، وتقويم الالتزامات الشهري.
- تقويم الالتزامات: مفتاح ألوان تحته (كهرماني مستحق خلال أسبوع، أخضر بعد كده، وأحمر للمتأخر)، والمتأخر مايختفيش لما يقع في شهر فات: بيتعلّم على خلية النهاردة ومبلغه في سطر تحته.
- ربط خصم الاشتراك: الخصم اللي بيوصل من متجر اشتراك مثبّت بيتسجل كخصم اشتراك مرة واحدة، ولو المبلغ اتغيّر بيتعلّم «اتغيّر» ومبلغ الاشتراك نفسه مايتغيّرش لوحده، وتاريخ الخصم الجاي بيتقدّم للأمام بس، والتثبيت بيربط خصومات السجل اللي فاتت.
- تذكير قبل التجديد: إشعار محلي الساعة ٩ الصبح قبل الخصم بعدد أيام بتحدده، الإذن بيتطلب لحظة تشغيل التذكير مش عند الفتح، والجدولة بترجع لوحدها بعد إعادة تشغيل التليفون. اشتراك اتوقف أو اتشال أو تذكيره اتقفل: تنبيهه بيتلغي.
- اللوجوهات: ٤٣ علامة بأسماء الدومين في `assets/logos`، كل واحدة بنسختها اللي البنك بينشرها في الوضعين، وكل صورة مقيس عليها التضاد (WCAG) قبل ما تدخل، والبلاطة بقت من الثيم بدل لون مخترع. ومنتقي البنوك بيعرض صف بالاسم بس للبنك اللي ماله علامة موثقة.
- منتقي جهات التقسيط بقى شبكة بعلامات (valU، tabby، فرصة، سهولة، حالًا، كونتكت، سيمبل، خزنة، Lucky) على بلاطة واحدة بنفس المقاس والظل في الثيمين، بدل ليستة أسماء.
- إذن الرسايل بيتطلب في أول فتح، مرة واحدة في عمر التثبيت، بجملة تقول الإذن لمين. وطول ما الإذن ناقص صف في الرئيسية بيقول إن الرسايل مش بتتقرا؛ ولو الرفض نهائي الصف بيقول المسار في إعدادات النظام والدوسة بتفتحها. ولما الإذن ناقص، شريحة «تتبع الرسائل» بتبقى «متوقف» بدل «نشط».
- المزامنة بقت تقول اللي حصل بالأرقام: كام رسالة مخزّنة، وكام اتطابقت، وليه الباقي ماتطابقش (مفيش حساب بيطابق بنكها وآخر أرقامها، أو بتنفع لأكتر من حساب، أو إنت رابطها أو فكّتها بإيدك، أو مش رسالة بنكية)، و«مفيش حساب» متقسومة بالبنك وآخر الأرقام بعدد كل مجموعة عشان تعرف أي حساب ناقص.
- حذف الحساب بيسيب رسايله: المعاملات بتفضل موجودة من غير حساب وبتفضل محسوبة في مجاميع الصرف والدخل، والتأكيد بيقول العدد بالنص، وأول مزامنة بعد كده بتربطهم بالحساب الجديد.
- الأيقونات بقت من مجموعة Phosphor في شريط التبويبات وصفوف الإعدادات وأيقونات التصنيفات وأزرار الهيدر، وخط ألكسندريا اتأكد باختبار إن الأرقام اللاتينية والهندية والعربي والإنجليزي كلهم من نفس العائلة.
- إصلاح: المصروف في هيدر الفترة بقى مجموع صفوف التصنيفات بعد تقريب واحد، فالأرقام المعروضة بتجمع لبعضها.
- الترقية من 1.7.1: الكروت اللي على تليفونه رصيدها كان «الحد الائتماني المتاح»، وبقى اللي عليها. الحد المعروف بيتحوّل بالحساب (الحد − المتاح)، والكارت اللي مالهوش حد مسجّل بيفضل رقمه زي ما هو وبيتعرض بمعناه القديم لحد ما الحد يتسجل، وأول ما يتسجل بيتحوّل. والكاش والحسابات المقفولة مابتتلمسش، ومفيش رقم بيتألف من غير حد.
- النسخة الاحتياطية بقت تقول جواها معنى رصيد الكارت، وملف قديم بيتحوّل عند الاستعادة بنفس تحويل الترقية — وإلا الاستعادة بعد التحديث كانت بترجّع الأرقام مقلوبة.
- «مسح كل الرسائل» بقى بيصفّر أرصدة الحسابات المفتوحة مع الرسايل، الكروت كمان: بعد المسح الكارت بيقول «المستحق 0» مش «حد متاح 0»، والحساب المقفول مابيتلمسش.
- **internal** اختبار لقطة إثبات لمنتقي جهات التقسيط، بيتكتب في كل رن زي لقطة اللوجوهات وبيتخطّى على الـCI لما المرجع مش موجود بدل ما يفشل.
- **internal** الصور المرجعية للشاشات اللي اتغيّرت (الأيقونات، التحليلات، منتقي البنوك، شيت الحساب) اتاخدت من جديد، واختبارات الترقية والاستعادة اشتغلت على السكيما الحقيقية بتاعة الوسم.
- **internal** ٥٣ كوميت من `test-menu-1.7.1-1007001` لـ`b475a6b`. النسخة دي اتنشرت يوم ١٤ ديسمبر بالوسم `test-menu-1.7.2-1007002` وبالرقم 1.7.2، والرقم اتصحح هنا لـ1.8.0 لأن اللي جواها مميزات جديدة، وده تغيير فرعي (minor) مش إصلاح. الوسم بيفضل باسمه لأنه اتنشر بيه.

<!-- lang:en -->
- The add-account sheet has five types instead of one choice, and the bank codes in the picker come from the Central Bank register.
- The card: a «الرصيد» field for what is owed, the credit limit in its own field, and «المتاح» computed on screen (limit − owed) and never stored. An import writes owed = limit − available when the limit is known; with no limit the figure stays as it is and the card is marked as needing one.
- An account's writings (last four digits) are more than one now, in an `account_tails` table (schema 15 → 16) filled from `last4`: they are unified before saving, matching uses all of them, any writing the account holder typed is accepted, and they move with the account when its numbers change.
- A card with no credit limit shows «حدد الحد الائتماني» above it; tapping opens the edit sheet on the limit field, and the row disappears the moment the limit is saved.
- The figure on the card is no longer called «الحد الائتماني المتاح»: the column stores the debt, so the label is «المستحق على الكارت» with the recorded limit on a line beneath it. The balance field in the edit sheet says only what it stores, «الرصيد», and a card gets the line «اللي على الكارت دلوقتي — المديونية».
- Account writings in the edit sheet work like the add sheet, and any writing whose messages are removed stays on the account with the save message saying how many.
- A wallet is identified by its number: the sheet takes the whole number, matching reads it unified, the number you type is stored as its last four digits, and upgrade 16 repairs a tail that had been cut at the front.
- The last-digits field now carries one example inside it in a faint style that is never saved, instead of being written twice in the label and the value.
- Review queue: a message matching more than one account is shown with a multiple choice, what will happen to each account beside it, and a warning that picking two counts the amount twice.
- The «الجديد في هذا الإصدار» screen: it appears once, on the first launch after the version changes, and opens at any time from Settings → عن التطبيق. The in-app changelog is read from `CHANGELOG.md` itself at launch, so the screen, the log and the file are one text.
- Analytics over a period you pick: today, yesterday, this week, last week, this month, last month. The header, the ring and the ranking follow the period, the period list states each one's net, and the week starts on Saturday. The month comparison stays monthly, with a title and a line that say so.
- An «الالتزامات والرصيد» section under the budgets card: bills and subscriptions in one list, a balance forecast built from your account balances and your actual average spending, and a monthly obligations calendar.
- The obligations calendar: a colour key beneath it (amber for due within a week, green after that, red for overdue), and an overdue item does not vanish when it falls in a past month: it is marked on today's cell with its amount on a line below.
- Subscription charge linking: a charge that arrives from a pinned subscription's shop is recorded once as a subscription charge; when the amount changed it is marked «اتغيّر» and the subscription's own amount is not changed, the next charge date only moves forward, and pinning links the charges already in the log.
- The renewal reminder: a local notification at 9 am, the number of days before the charge that you choose, the permission asked at the moment the reminder is turned on rather than at launch, and the schedule restoring itself after a phone restart. A subscription that is stopped, removed or has its reminder turned off has its notification cancelled.
- The logos: 43 marks named by domain in `assets/logos`, each in the version its brand publishes for each theme, every image measured for contrast (WCAG) before it goes in, and the plate now comes from the theme instead of an invented colour. The bank picker shows a name-only row for a bank with no verified mark.
- The instalment provider picker is a grid with marks (valU, tabby, فرصة, سهولة, حالًا, كونتكت, سيمبل, خزنة, Lucky) on one plate with the same size and shadow in both themes, instead of a list of names.
- The message permission is asked on first launch, once in the life of the install, in a sentence that says what the permission is for. While it is missing, a row on the home screen says the messages are not being read; if the refusal was permanent the row names the path in system settings and tapping it opens that path. While the permission is missing, the «تتبع الرسائل» chip reads «متوقف» instead of «نشط».
- Sync now says what happened in numbers: how many messages were stored, how many matched, and why the rest did not (no account matching the bank and last digits, a message that fits more than one account, one you linked or unlinked yourself, or not a bank message). The «مفيش حساب» figure is split by bank and last digits with a count per group, so you can see which account is missing.
- Deleting an account keeps its messages: the transactions stay, with no account, and stay counted in the spending and income totals; the confirmation states the number in words, and the first sync after that attaches them to the new account.
- The icons come from the Phosphor set in the tab bar, the settings rows, the category icons and the header buttons, and a test confirms the Alexandria font draws Latin digits, Arabic-Indic digits, Arabic and English from the same family.
- Fix: the spending figure in the period header is now the sum of the category rows after a single rounding, so the numbers shown add up.
- Upgrading from 1.7.1: the cards on his phone had «الحد الائتماني المتاح» as their balance and now hold what is owed. A known limit is converted by the rule (limit − available); a card with no recorded limit keeps its figure and is shown with its old meaning until a limit is saved, and converts the moment it is. Cash and closed accounts are not touched, and no figure is invented without a limit.
- The backup now records what a card's balance means, and an old file is converted on restore by the same upgrade rule — otherwise a restore after the update would bring the figures back inverted.
- «مسح كل الرسائل» now zeroes the balances of the open accounts along with the messages, cards included: after the clear a card reads «المستحق 0», not «حد متاح 0», and a closed account is not touched.
- **internal** A proof capture test for the instalment provider picker, written on every run like the logos capture and skipped on CI when the reference image is missing instead of failing.
- **internal** The reference images for the screens that changed (icons, analytics, bank picker, account sheet) were taken again, and the upgrade and restore tests ran on the real schema from the tag.
- **internal** 53 commits from `test-menu-1.7.1-1007001` to `b475a6b`. That build was published on 14 December under the tag `test-menu-1.7.2-1007002` with the number 1.7.2, and the number is corrected here to 1.8.0 because it carries new features, which is a minor change and not a fix. The tag keeps its name because it was published under it.
## [1.7.1] - 2026-12-14

<!-- lang:ar -->
- صف «مسح كل الرسائل» في الإعدادات ← بياناتك، جنب «إعادة قراءة كل الرسائل»: بيمسح الرسايل المحفوظة بس (المعاملات وقايمة اللي المحلّل مارضيهاش)، ويسيب الحسابات والأرصدة والخطط والاشتراكات زي ما هي.
- التأكيد بيقول العدد بالظبط («هيتحذف N رسالة محفوظة») وبيقول صريح إن الحسابات والأرصدة مش هتتلمس، والحذف نهائي.
- بيرفض يمسح وسط استيراد شغّال، وبعد المسح علامة آخر استيراد بتتحرك فالرسايل القديمة ماترجعش لوحدها.

<!-- lang:en -->
- A «مسح كل الرسائل» row in Settings → بياناتك, beside «إعادة قراءة كل الرسائل»: it clears the stored messages only (the transactions and the list the parser rejected) and leaves accounts, balances, plans and subscriptions as they are.
- The confirmation states the exact number («هيتحذف N رسالة محفوظة») and says plainly that accounts and balances are not touched and the deletion is final.
- It refuses to clear while an import is running, and after the clear the last-import mark moves forward so old messages do not come back on their own.

## [1.7.0] - 2026-12-14

<!-- lang:ar -->
- صفحة «خطة جديدة» بقى فيها طريقتين: «القسط والعدد» تكتب القسط والشهور والإجمالي بيتحسب بالضرب، أو «المبلغ والفائدة» تكتب المبلغ والنسبة والتطبيق يحسب الفايدة والإجمالي والقسط. مفيش قسمة في أي مكان.
- الفايدة مرة واحدة على المبلغ كله، والقسط بيتقرّب للقرش، وآخر قسط بياخد فرق القرش عشان مجموع الأقساط يساوي الإجمالي بالظبط — والسطر ده مكتوب على الشاشة.
- كارت المعاملة: لوجو البنك بصورته بدل الحروف، والرسالة الأصلية بأربع سطور بالكتير، و«الحد الائتماني المتاح» على كارت الائتمان بدل «الرصيد المتاح».
- الإعدادات: آخر صف بقى بيطلع كامل فوق شريط التبويبات، وقائمة ⋮ اتشالت وأدوات الاختبار بقت صفوف في الإعدادات تحت «الاختبار».
- سطر «عندك جدول الأقساط في صورة؟» اتشال من شاشة الخطة لحد ما مسار الصورة يبقى موجود.

<!-- lang:en -->
- The «خطة جديدة» page has two modes: «القسط والعدد», where you type the instalment and the months and the total is the product, or «المبلغ والفائدة», where you type the amount and the rate and the app works out the interest, the total and the instalment. Nothing is divided anywhere.
- Interest is charged once on the whole amount, the instalment is rounded to the piastre, and the last instalment takes the piastre difference so the instalments add up to the total exactly — and that line is on the screen.
- The transaction card: the bank's logo as an image instead of letters, the original message in at most four lines, and «الحد الائتماني المتاح» on a credit card instead of «الرصيد المتاح».
- Settings: the last row now scrolls fully above the tab bar, the ⋮ menu is gone, and the test tools are rows in Settings under «الاختبار».
- The line «عندك جدول الأقساط في صورة؟» was removed from the plan screen until the image path exists.

## [1.6.0] - 2026-12-13

<!-- lang:ar -->
**1.6.0 (8)**

- صفحة «الاشتراكات والأقساط»: تاب الأقساط بإجمالي القسط الشهري والتوقّع والقسط الجاي، وتاب الاشتراكات بتشغيل وإيقاف، وتفاصيل الخطة بسجل دفعاتها وتذكير قبل كل قسط.
- خطة جديدة: المبلغ والعدد، والمعاينة بالقسط الشهري وآخر قسط، وأسماء شركات التقسيط. لو المبلغ مش بينقسم بالتساوي الحفظ مقفول لحد ما تتقرر قاعدة التقريب.
- كارت على الرئيسية تحت الرصيد بيفتح الصفحة، ونفس أرقامها.
- نص الرسالة الأصلية بيتعرض باتجاهه: رسالة إنجليزي جوه شاشة عربي بقت النقطة في آخرها في مكانها الصح، في كل الشاشات اللي بتعرض رسالة خام.
- المرسل اللي مالوش بنك في السجل بياخد أول حرف من كل كلمة («MW»، «PS») بدل حرفين مقطوعين من أول كلمة.
- شحن رصيد الموبايل عنوانه «شحن رصيد موبايل» وتصنيفه «فواتير واتصالات»، مش قطعة من نص الرسالة ولا «رسوم بنكية» بسبب «Service Fee».
- رسالة تحويل بتحكي رسومها («Transfer Fee» و«Total Debited») بقت تحويل، مش رسوم بنكية.

**1.6.0 (7)**

- قراءة الرسايل بقت أوسع: «ج.م» كعملة، ورسالة الرصيد لوحدها مش حركة، و«عكس عملية» بالعربي دخل، وشحن الموبايل الإنجليزي مصروف، و«استخدام البطاقة» بتتقري، واسم التاجر من الأقواس ومن «for your X subscription»، واسم البنك مش اسم تاجر.
- تحويل المحفظة: الطرف التاني بيتخزن ويتعرض، والرسالة نوعها تحويل محفظة، وفيه خانة اختيارية لرقم المحفظة على الحساب.
- معاملات المحاكاة: صفحة بتوريك الصفوف المولّدة قبل الحذف، والحذف بيرجّع أثرها على الرصيد، وبيشيل الحسابات الأربعة المزروعة بس لو مفيش عليها رسالة حقيقية.
- إعادة قراءة الرسايل المحفوظة بالقراءة الجديدة، وبتقولك كام صف هيتغيّر قبل ما تنفّذ.
- قايمة المعاملات: «لسه فيه معاملات أقدم» بيختفي لما الكل يتحمّل، وتحديث الخلفية مش بيرجّع القايمة لأول صفحة.
- إصلاح بطاقة الائتمان: مابقتش تعرض حد متاح بالسالب، وبتنتظر رسالة بالحد.
- رقم الإصدار اللي في الإعدادات بقى بيتقري من التطبيق نفسه، فمش ممكن يقول رقم قديم.

<!-- lang:en -->
**1.6.0 (8)**

- The «الاشتراكات والأقساط» page: an instalments tab with the monthly instalment total, the forecast and the next instalment, a subscriptions tab with on and off, and a plan detail with its payment log and a reminder before each instalment.
- A new plan: the amount and the number of months, the preview with the monthly instalment and the last one, and the names of the instalment companies. If the amount does not divide evenly, saving stays locked until a rounding rule is decided.
- A card on the home screen under the balance opens the page with the same numbers.
- The original message is drawn in its own direction: an English message inside an Arabic screen now puts its full stop where it belongs, on every screen that shows a raw message.
- A sender with no bank on the register takes the first letter of each word («MW», «PS») instead of two letters cut from the first word.
- A mobile top-up is titled «شحن رصيد موبايل» and filed under «فواتير واتصالات», instead of a piece of the message text or «رسوم بنكية» because of the words «Service Fee».
- A transfer message that mentions its fee («Transfer Fee» and «Total Debited») is a transfer, not a bank fee.

**1.6.0 (7)**

- Reading is wider: «ج.م» counts as a currency, a balance-only message is not a movement, «عكس عملية» in Arabic is income, an English mobile top-up is spending, «استخدام البطاقة» is read, the merchant name comes from the brackets and from «for your X subscription», and the bank's name is never taken as a merchant.
- A wallet transfer: the other side is stored and shown, the message is typed as a wallet transfer, and the account has an optional field for the wallet's number.
- Simulated transactions: a page that shows the generated rows before deleting them, a delete that reverses their effect on the balance, and the four seeded accounts removed only when no real message sits on them.
- Re-reading the stored messages with the new reading, telling you how many rows will change before it runs.
- The transaction list: «لسه فيه معاملات أقدم» disappears once everything is loaded, and a background refresh no longer returns the list to the first page.
- Credit card fix: it no longer shows a negative available limit, and it waits for a message that carries the limit.
- The version in Settings is read from the app itself, so it cannot show an old number.

## [1.5.0] - 2026-12-12

<!-- lang:ar -->
**1.5.0 (6)**

- قايمة «رسائل محتاجة مراجعة»: الرسالة اللي مش عارفين نقراها بقت بتستناك، تسجّلها أو تتجاهلها، بدل ما تفضل في الصندوق من غير ما تعرف.
- قفل التطبيق: بصمة أو رقم سر الجهاز، ومدة بتحددها قبل ما يقفل، والأرقام مش بتبان في صورة التطبيقات الأخيرة.
- فلتر في الرئيسية بالحساب، وفيه «من غير حساب» عشان تشوف اللي لسه محتاج تحديد.
- شريط الأرقام فوق بقى بيحسب المعاملات المربوطة بحساباتك بس، فالمجموع ما بيتلخبطش بمعاملة من غير حساب.
- إصلاح آخر أربعة أرقام: الحساب المقنّع بقى بياخد الأربعة اللي بعد القناع، مش أول أربعة في الرسالة.
- المحاكاة الكبيرة بقت بتحط كل رسالة على بنكها، فالمعاملات بتتربط بحساباتها، والرسايل المولّدة معلّمة، وفيه مسح آمن للمولّد بس بدل مسح كل حاجة.

<!-- lang:en -->
**1.5.0 (6)**

- A «رسائل محتاجة مراجعة» list: a message we cannot read waits for you to record it or dismiss it, instead of sitting in the inbox unnoticed.
- App lock: the device fingerprint or passcode, a timeout you choose before it locks, and the figures kept out of the recent-apps preview.
- A filter on the home screen by account, with «من غير حساب» for the ones still unassigned.
- The figures bar at the top counts only the transactions attached to your accounts, so the total is not thrown off by an unassigned one.
- Last-four-digits fix: a masked account takes the four digits after the mask, not the first four in the message.
- The big simulation now puts each message on its own bank, so the transactions attach to their accounts, the generated messages are marked, and there is a safe clear for the generated ones only instead of clearing everything.
## [1.4.0] - 2026-12-12

<!-- lang:ar -->
**1.4.0 (5)**

- التطبيق شايل خطه جواه، فشكله زي ما هو على أي تليفون.
- كارت الحساب بياخد ألوان البنك ونقشته، واللوجو بقى له هامش بدل ما يبقى لازق في الحرف.
- منتقي المحافظ فيه قسم للمحافظ وبحث، وكل محفظة ليها علامتها.
- فلتر وترتيب على آخر المعاملات.
- مزامنة الحسابات: بتربط الرسائل القديمة بحساباتك، وبتوريك اللي هيتغيّر قبل ما تحفظ.
- قايمة بالمعاملات اللي من غير حساب، تحددها بإيدك من الإعدادات.
- إصلاح الرصيد: المعاملة اللي بتتسجل على حساب بتحرّكه، سواء التطبيق كان مفتوح أو مقفول، وسواء الربط كان لوحده أو بإيدك.
- خانة الرصيد بقت تقرا الأرقام العربية.
- الرسالة الواحدة مابقتش تتحول لمعاملتين.
- شريحة الحالة بقت تقول حاجة واحدة بدل اتنين.

<!-- lang:en -->
**1.4.0 (5)**

- The app carries its own font, so it looks the same on any phone.
- The account card takes the bank's colours and pattern, and the logo has a margin instead of sitting against the letter.
- The wallet picker has a wallets section and a search, and every wallet has its mark.
- A filter and a sort on the latest transactions.
- Account sync: it attaches old messages to your accounts and shows what will change before you save.
- A list of the transactions with no account, which you assign by hand from Settings.
- Balance fix: a transaction recorded on an account moves it, whether the app was open or closed, and whether the link was automatic or made by hand.
- The balance field reads Arabic-Indic digits.
- One message no longer turns into two transactions.
- The status chip says one thing instead of two.

## [1.3.0] - 2026-12-12

<!-- lang:ar -->
**1.3.0 (4)**

### مميزات وتغييرات في السلوك
- اسم المعاملة بيتاخد من نص الرسالة بس. لو النص فيه اسم تاجر أو اسم شخص بيفضل زي ما هو (CARREFOUR EGYPT، JOHN DOE، UBER EGYPT)، ولو مافيهوش اسم بيظهر نوع العملية: «سحب ATM»، «مرتب»، «إيداع من 01098765432»، «تحويل إلى 01012345678»، «فاتورة كهرباء»، «إيداع بطاقة»، «خصم من الحساب».
- اسم البنك اللي بعت الرسالة مابقاش يتسجل كاسم تاجر. ده كان الحل الاحتياطي، فكان خصم من غير اسم بيتسمى «NBE».
- الرقم اللي في الرسالة بيفضل في العنوان جنب النوع بدل ما يتشال: «إيداع من 01098765432»، «تحويل إلى 01012345678».
- السحب عنوانه «سحب ATM» واسم الفرع اللي في الرسالة ما بيتستخدمش. ده بدل سلوك 1.2.0 اللي كان بيكتب اسم الفرع.
- علامة البنك في الصف بقت لوجو البنك على بلاطة بدل كود الحروف. والبنك اللي مالهوش ملف لوجو (فودافون كاش مش على سجل البنك المركزي) بيفضل بحروفه، فالمساحة مابتفرغش.
- السطر التاني في الصف مابقاش بيكرر العنوان: العنوان اللي نوعه عملية بيكتب «رسالة SMS» بس، والعنوان اللي اسم تاجر بيفضل معاه تصنيفه.
- السحب بيتصنّف `atm_withdrawal` بدل «أخرى»، والمرتب بيتصنّف `salary`.

### داخلي — مش بيحرك الرقم
- **internal** السكيما ٦: الصفوف الموجودة في القاعدة بتتسمى من جديد مرة واحدة وقت الترقية من ٥ لـ٦، وبس لما يكون العنوان المخزّن هو نفسه اللي كانت القاعدة القديمة هتكتبه من نفس نص الرسالة. العنوان اللي عدّله بإيده، والعنوان الفاضي، والصف اللي مالهوش مرسل مخزّن (مكتوب قبل السكيما ٢، لما كانت القاعدة القديمة بتستخدم المرسل كاسم افتراضي) بيفضلوا زي ما هما بدل ما يتخمنوا. التشغيل بيكتب عدده بنفسه — اتغيّر / فضل / مفيش مرسل — في `app_meta` تحت `labels_backfill_1_3_0`، وهو نفسه اللي بيمنع تشغيل تاني. التكلفة على تليفونه: من ثانية لثانيتين في أول فتحة بعد التحديث، مرة واحدة.
- **internal** `categoryFor` بقى يفهم القيمة المخزّنة اللي بتساوي الاسم العربي للتصنيف نفسه، فالمحلّل بيخزّن أسماء السجل («سحب ATM»، «راتب») من غير كلمة لكل تصنيف.
- **internal** `ParsedSmsResult.operation` بقى شايل النوع اللي العنوان اتكتب منه.
- **internal** الصور المرجعية اللي بتعرض قايمة المعاملات اتاخدت تاني على رندر الـCI لـnav_capture وdetail_sheet_capture وmerchants_alias_capture وanalytics_capture وanalytics_summary_capture.

<!-- lang:en -->
**1.3.0 (4)**

### Minor — new features and behaviour changes
- A transaction row is named from the message body only. When the body names a merchant or a person the name is unchanged (CARREFOUR EGYPT, JOHN DOE, UBER EGYPT); when it names nobody the row shows the operation: «سحب ATM», «مرتب», «إيداع من 01098765432», «تحويل إلى 01012345678», «فاتورة كهرباء», «إيداع بطاقة», «خصم من الحساب».
- The bank that sent the SMS is never used as the merchant name any more. That was the fallback, so an unnamed debit used to be titled «NBE».
- A number the message states stays in the title next to the type instead of being dropped: «إيداع من 01098765432», «تحويل إلى 01012345678».
- A withdrawal is titled «سحب ATM» and the branch it names is not used. This replaces the 1.2.0 behaviour that printed the branch name.
- The bank marker in the row is the bank's own logo on a plate instead of the text code. A bank with no logo file (Vodafone Cash is not on the CBE register) keeps its text monogram, so the space is never empty.
- The row's subtitle no longer repeats the title: a type title carries «رسالة SMS» only, a merchant title keeps its category.
- A withdrawal lands on the `atm_withdrawal` category instead of «أخرى», and salary on `salary`.

### Internal — does not move the number
- **internal** Schema 6. Rows already in the database are relabelled once, during the 5 → 6 upgrade, and only when the stored title is exactly what the old rule would have written from the same message text. A title he edited by hand, an empty title, and a row with no stored sender (written before schema 2, where the old rule used the sender as the default name) are left alone rather than guessed at. The run writes its own counts — changed / kept / no sender — to `app_meta` under `labels_backfill_1_3_0`, which is also what stops a second run. Cost on his phone: order of one to two seconds on the first launch after the update, once.
- **internal** `categoryFor` resolves a stored value that equals a category's own Arabic name, so the parser stores registry labels («سحب ATM»، «راتب») without a keyword entry per category.
- **internal** `ParsedSmsResult.operation` carries the kind the title came from.
- **internal** The reference images that show the transaction list were taken again on the CI renderer for nav_capture, detail_sheet_capture, merchants_alias_capture, analytics_capture and analytics_summary_capture.
## [1.2.0] - 2026-12-12

<!-- lang:ar -->
**1.2.0 (3)**

### مميزات وتغييرات في السلوك
- الاستيراد القديم للرسايل بقى تحت «استيراد من الرسايل القديمة» في الإعدادات، بياناتك، ومابيتعملش غير لما تدوس عليه.
- فتح التطبيق بقى بيستورد الرسايل الجديدة بس. مسح البيانات بيسيب التطبيق فاضي، والرسايل القديمة مابقتش تتدخل مع كل فتح.
- التحليلات بقت بقاعدة صرف واحدة في كل مكان: النقل بين حساباتك مش دخل ولا مصروف، والتحويل لشخص تاني مصروف، والاسترداد بيقلل المصروف بدل ما يتحسب دخل.

### إصلاحات
- الحلقة والقايمة المرتبة وكارت ملخص الشهر بقوا بيطبعوا نفس الأرقام لنفس الشهر، فالنسبة اللي في الحلقة بتطابق الصف اللي تحتها.

### داخلي — مش بيحرك الرقم
- **internal** السكيما ٥، ومعاها علامة في `app_meta` لطابور الاستيراد.
- **internal** كل مجموعة لقطات بتصوّر قاعدة بياناتها هي، مش قاعدة مشتركة للرن كله، والصورة المرجعية الغايبة بقت تفشّل الاختبار بدل ما تعدّي في صمت.
- **internal** اختبار بيثبت اسم التاجر اللي بينتهي بنقطة. المحلّل كان بيتعامل معاه أصلاً، ومفيش حاجة في التطبيق اتغيّرت عشانه.

### حد معروف
- **internal** مسح التخزين من إعدادات أندرويد نفسها مابيفرقش عن تثبيت جديد، فالرسايل بتتستورد تاني من تاريخ التثبيت. المسح من جوه التطبيق بيسيبه فاضي، وده المسار المدعوم.

<!-- lang:en -->
**1.2.0 (3)**

### Minor — new features and behaviour changes
- The old SMS backlog is now behind «استيراد من الرسايل القديمة» in Settings, بياناتك. It is imported only when he presses it.
- Launch imports new messages only. Clearing the data leaves the app empty, and the old backlog is no longer pulled in on every start.
- Analytics uses one spending rule everywhere: a move between his own accounts is neither income nor spending, a transfer to another person is spending, and a refund reduces spending instead of counting as income.

### Patch — fixes only
- The ring, the ranked list and the month summary card now print the same numbers for the same month, so the percentage in the ring matches the row under it.

### Internal — does not move the number
- **internal** The database schema is 5, with an `app_meta` watermark for the import backlog.
- **internal** Each capture suite photographs its own database instead of a run-wide shared one, and a missing reference image now fails the test instead of passing silently.
- **internal** A test now pins the merchant name that ends at a full stop. The parser already handled it; nothing in the app changed for it.

### Known limit
- **internal** Clearing storage from Android's own settings cannot be told apart from a fresh install, so it imports messages from the install date again. Clearing from inside the app keeps it empty, and that is the supported path.

Commits: `v0.0.2-combined..68701b6` (9 commits).

## [1.1.0] - 2026-12-12

<!-- lang:ar -->
**1.1.0 (2)** — الوسم `v0.0.2-combined` وقت ما اتنشر؛ تاني بناء وصله.

### مميزات وتغييرات في السلوك
- سجل ٥١ تصنيف مع تصنيفات يضيفها بنفسه، وترقية بتحافظ على كل صف موجود.
- سجل البنك المركزي الكامل مع اللوجوهات الرسمية، ومنتقي بنوك وقت إضافة الحساب.
- شريحة الكارت، وتفصيل الصرف المرتّب، وصفحة الإعدادات، وشاشة سجل الأعطال.
- تحليلات بالتاجر، صف لكل تاجر، وبدأت بكارفور.
- الرسالة اللي بتوصل والتطبيق مفتوح بتتستورد على طول، والطابور بيتفضّى لما التطبيق يرجع للمقدمة.

### إصلاحات
- الصف اللي في الطابور ومش مقروء مابيتأكدش أبداً، فبيتعاد بدل ما يضيع.
- المحلّل مابيستخدمش اسم البنك كاسم تاجر لما الرسالة بتقول اسم، وبيقرا أرقام الكارت المقنّعة والتاجر اللي بعد المبلغ.
- النقل بين حساباتك بيتسجل خصم على الحساب اللي الفلوس خرجت منه، ومصنّف تحويل، ومش داخل في الدخل ولا المصروف.

### داخلي — مش بيحرك الرقم
- **internal** طبقة القاعدة هي بتاعة بناء الصبح، وكل خدمة بتستخدم مقبضها هي بدل المشترك.

<!-- lang:en -->
**1.1.0 (2)** — tagged `v0.0.2-combined` when it was published; the second build he received.

### Minor — new features and behaviour changes
- A 51-category registry with custom categories he can add himself, and a migration that keeps every existing row.
- The full Central Bank bank register with the official logos, and a bank picker when adding an account.
- Card chip, ranked spending breakdown, settings page and a crash-log screen.
- Analytics by shop, one row per shop, starting with Carrefour.
- A message that arrives while the app is open is imported straight away, and the queue is drained when the app comes back to the foreground.

### Patch — fixes only
- A queued record that cannot be read is never acknowledged, so it is retried rather than lost.
- The parser never uses the bank name as the merchant when the message names one, and reads masked card tails and the merchant named after the amount.
- A move between his own accounts is recorded as a debit on the account the money leaves, filed as a transfer, and left out of both income and spending.

### Internal — does not move the number
- **internal** The database layer is the one from the morning build, and each service uses its own handle instead of the shared one.

Commits: `v0.0.1-morning..v0.0.2-combined` (22 commits).

## [1.0.0] - 2026-12-12

<!-- lang:ar -->
**1.0.0 (1)** — الوسم `v0.0.1-morning` وقت ما اتنشر؛ أول بناء وصله.

### أول بناء
- بيقرا رسايل وملاحظات البنوك والمحافظ المصرية، وبيخزّن كل حاجة في قاعدة SQLite محلية، وبيعمل نسخة احتياطية ويرجّعها من ملف JSON.
- واجهة عربية من اليمين للشمال، بوضع نهاري وليلي.

### إصلاحات
- شايل اختبار الـ1000 رسالة الإلزامي، وتأكيد قبل مسح البيانات، وفحص الرسايل المكررة، وحل احتياطي لمطابقة الحساب، وأولوية تصنيف التحويل، والتحقق من ملف النسخة الاحتياطية.

<!-- lang:en -->
**1.0.0 (1)** — tagged `v0.0.1-morning` when it was published; the first build he received.

### Major — the first build
- Reads SMS and notifications from Egyptian banks and wallets, stores everything in a local SQLite database, and backs up and restores to JSON.
- Arabic interface, right to left, with a dark and a light theme.

### Patch — fixes only
- Carries the mandatory 1000-message test, a confirmation before clearing data, duplicate-message checks, an account-matching fallback, transfer classification priority, and JSON backup validation.

The second build also displayed 1.0.0 in the app, because the version was not
being stepped per build yet. It is written here as 1.1.0 so the history reads in
order; nothing he installed reported 1.1.0 at the time.

Commit: `1e24711`, tagged `v0.0.1-morning`.
