# 💳 محفظتي الذكية

تطبيق أندرويد بيقرا رسائل البنوك والمحافظ المصرية ويحوّلها لمعاملات مفهومة: صرفت كام، فين، ورصيدك بقى كام بعدها. الواجهة عربية بالكامل من اليمين للشمال، بوضع ليلي ونهاري، وكل بياناتك على تليفونك.

النسخة الحالية: **1.7.2**.

## التطبيق بيعمل إيه

- يقرا رسالة البنك أو المحفظة ويستخرج منها المبلغ والتاجر وآخر أربعة أرقام والرصيد اللي بعد العملية، ويسيب اللي مش حركة (زي رسالة كود التحقق).
- يعرف نوع العملية: خصم، إيداع، استرداد، أو تحويل بين حساباتك.
- يعرض كل معاملة على كارت شكله زي رسالة البنك: لوجو البنك نفسه، والمبلغ، والتاجر والتاريخ وآخر أربعة أرقام، والرسالة الأصلية زي ما البنك بعتها (بأربع سطور). ولو الحساب كارت ائتمان بيظهر «المستحق على الكارت» (المديونية) والحد الائتماني المسجّل في سطر تحته.
- يحسب رصيد كل حساب من الحركات اللي بتتسجل عليه، ويجمع المصروف بالشهر وبالتصنيف، ويقارن الشهور جنب بعض.
- شاشة إضافة الحساب: بتختار النوع (خمسة أنواع)، وتكتب الرصيد، أو اللي على الكارت مع الحد الائتماني، وأكتر من كتابة للحساب (آخر أربعة أرقام) كلها بتتطابق.
- يخليك تعدّل اسم التاجر أو نوع العملية أو الحساب أو التصنيف، والتصنيف اللي تختاره بيتحفظ كقاعدة للرسايل الجاية من نفس المتجر.
- يحتفظ بميزانية شهرية لكل تصنيف، وبيقولك كام واحدة عدّت الحد.
- يقرا رسايلك ويقترح اشتراكات متكررة، وتثبّتها أو تتجاهلها.
- صفحة «الاشتراكات والأقساط»: تاب «أقساط» بإجمالي القسط الشهري والتوقّع والقسط الجاي وقايمة الخطط، وتاب «اشتراكات»، وتفاصيل الخطة بسجل دفعاتها وتذكير قبل كل قسط. و«خطة جديدة» بطريقتين: القسط والعدد، أو المبلغ والفائدة.
- يعرض رسائل محتاجة مراجعة — اللي مقدرناش نقراها — عشان تسجّلها أو تتجاهلها بسبب مكتوب.
- يزامن الرسائل القديمة مع حساباتك بعد ما تظبطها، ويوريك اللي هيتغيّر قبل ما تحفظ، وفيه «إعادة قراءة» للرسائل المحفوظة بعد أي تحسين في القراءة.
- يفلتر المعاملات بالحساب، وفيه «من غير حساب» لللي لسه محتاج تحديد، مع ترتيب وترقيم صفحات.
- يقفل التطبيق بالبصمة أو رقم سر الجهاز، والأرقام مش بتبان في صورة التطبيقات الأخيرة.
- في نسخة الاختبار بس (زي اللي بتتبني للمراجعة): «قائمة الاختبار اليدوي»، و«مُحاكي الرسائل البنكية» بـ14 سيناريو، و«اختبار إلزامي لـ1000 رسالة».

## الصفحات

- **الرئيسية**: إجمالي الرصيد المتاح، الإضافة والخصم، كارت الأقساط، بطاقاتك وحساباتك، وأحدث المعاملات التلقائية مع التصفية والترتيب.
- **التحليلات**: تحليل المصاريف الشهرية، المصاريف بالترتيب، ملخص الميزانيات، وملخص الاشتراكات.
- **الإعدادات**: المظهر واللغة؛ بياناتك (النسخة الاحتياطية والاسترداد، استيراد من الرسايل القديمة، مزامنة الحسابات، معاملات من غير حساب، قواعد التصنيف، رسايل محتاجة مراجعة، تصدير الرسايل الخام، إعادة قراءة كل الرسائل، مسح كل الرسائل، ومعاملات المحاكاة في نسخة الاختبار)؛ القفل والخصوصية؛ المساعدة (اتصل بينا، سجل الأعطال)؛ عن التطبيق؛ و«الاختبار» في نسخة الاختبار بس.
- **الاشتراكات والأقساط**: التابين وتفاصيل الخطة وشاشة «خطة جديدة».

## بيقرا من فين

من رسائل البنوك والمحافظ اللي بتوصل على تليفونك، بقراءة مباشرة من صندوق الرسائل بالإذن اللي بتديه للتطبيق. مفيش سيرفر ومفيش حساب على الإنترنت.

## بيتخزن إيه وفين

- كل حاجة في قاعدة بيانات SQLite محلية جوه التطبيق، على التليفون بس.
- مفيش رفع لأي سيرفر ولا نسخة على السحابة.
- النسخة الاحتياطية ملف JSON بتطلعه بنفسك من الإعدادات ← بياناتك، وتحتفظ بيه فين ما تحب، وترجّعه من نفس المكان. مفيش نسخة تلقائية.
- سجل الأعطال بيتخزن محلي كمان، من غير أرقام حسابات ولا مبالغ ولا نص رسائل. ومفيش حاجة بتتبعت لوحدها: لو حبيت تشارك السجل، التطبيق بيجهّز الملف وإنت اللي بتختار تبعته فين.

## إزاي تبنيه

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

الملف الناتج في `build/app/outputs/flutter-apk/app-release.apk`. البناء العادي بيوقّع بمفتاح الـdebug لحد ما مفتاح النشر يتحط، فأي نسخة جديدة مش هتركب فوق اللي قبلها من غير ما تشيلها الأول. ونسخة الاختبار اللي بتتبني بـ`--dart-define=SHOW_TEST_MENU=true` بتوقّع بمفتاح اختبار ثابت (`android/test-signing/testmenu.jks`)، فنسخ الاختبار بتركب فوق بعضها وبياناتها بتفضل.

اختبارات الشاشات بتقارن صور مرجعية في `test/shots` و`test/goldens`، والصور المرجعية بتتاخد من تشغيل CI مش من جهاز، عشان الرسم يبقى واحد في كل مرة.

## النسخة

1.7.2. السجل الكامل في [CHANGELOG.md](CHANGELOG.md)، ونفس السجل جوه التطبيق في الإعدادات ← عن التطبيق ← سجل التغييرات. رقم النسخة بيتحرك حسب نوع التغيير (major/minor/patch)، والاسم هو الرقم لوحده من غير رقم بناء في أقواس. أندرويد لسه محتاج `versionCode` رقم صحيح، فبيتحسب في `android/app/build.gradle` من نفس الاسم: major × 1000000 + minor × 1000 + patch — يعني 1.7.0 = 1007000 و1.7.1 = 1007001 و1.7.2 = 1007002 — ومش مكتوب في مكان تاني.

---

# Smart Wallet (محفظتي الذكية)

An Android app that reads Egyptian bank and wallet SMS and turns each message into a transaction: how much you spent, where, and what the balance became after it. The interface is Arabic and right to left, with a dark and a light theme, and all your data stays on your phone.

Current version: **1.7.2**.

## What the app does

- Reads a bank or wallet message and extracts the amount, the merchant, the last four digits, and the balance after the operation, and ignores messages that are not a movement (a verification code, for example).
- Works out the kind of movement: debit, credit, refund, or a transfer between your own accounts.
- Draws each transaction as a card that reads like the bank's own message: the bank's real logo, the amount, the merchant, the date and the last four digits, and the original message in up to four lines. On a credit card the figure reads «المستحق على الكارت», the debt, with the recorded credit limit on a line beneath it.
- Keeps each account's balance from the movements recorded on it, groups spending by month and by category, and compares months side by side.
- The add-account sheet: pick the type (five of them), enter a balance, or what is owed on a card with its credit limit, and record more than one writing (last four digits) for the account, all of which match.
- Lets you edit a transaction's merchant, type, account or category, and remembers the category you chose as a rule for later messages from the same merchant.
- Keeps a monthly budget per category and tells you how many have gone over.
- Reads your messages and suggests recurring subscriptions for you to pin or dismiss.
- The «الاشتراكات والأقساط» page: an «أقساط» tab with the monthly instalment total, the forecast, the next instalment and the plan list, an «اشتراكات» tab, a plan detail with its payment log and a reminder before each instalment, and «خطة جديدة» in two modes: instalment and months, or amount and rate.
- Lists the messages it could not read, so you can record them as a transaction or dismiss them with a recorded reason.
- Syncs old messages onto your accounts once you have set them up, shows what will change before you save, and can re-read the stored messages after a parsing improvement.
- Filters the transaction list by account, with a «من غير حساب» filter for the ones still unassigned, plus sorting and paging.
- Locks the app behind the device fingerprint or passcode, and keeps the figures out of the recent-apps preview.
- In a test build only (the ones built for review): «قائمة الاختبار اليدوي», «مُحاكي الرسائل البنكية» with 14 scenarios, and «اختبار إلزامي لـ1000 رسالة».

## Screens

- **الرئيسية**: total available balance, income and expense, the instalments card, your cards and accounts, and the latest automatic transactions with filtering and sorting.
- **التحليلات**: monthly spending breakdown, spending ranked, budget summary, subscription summary.
- **الإعدادات**: appearance and language; your data (backup and restore, import from old messages, account sync, transactions with no account, category rules, messages needing review, export of raw messages, re-reading every message, clearing every message, and simulated transactions in a test build); lock and privacy; help (contact us, crash log); about; and «الاختبار» in a test build only.
- **الاشتراكات والأقساط**: the two tabs, the plan detail, and «خطة جديدة».

## What it reads

Bank and wallet SMS that arrive on your phone, read directly from the phone's message inbox with the permission you grant. There is no server and no online account.

## What is stored, and where

- Everything lives in a local SQLite database inside the app, on the phone only.
- Nothing is uploaded to a server, and there is no copy in the cloud.
- The backup is a JSON file you export yourself from Settings → بياناتك, keep wherever you like, and restore from the same place. There is no automatic backup.
- The crash log is stored locally too, with no account numbers, no amounts and no message text. Nothing is sent on its own: if you want to share the log, the app prepares the file and you choose where it goes.

## How to build it

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The output is `build/app/outputs/flutter-apk/app-release.apk`. The ordinary build is signed with the debug key until a release key is added, so a new build will not install over the previous one without uninstalling it first. The test build, made with `--dart-define=SHOW_TEST_MENU=true`, is signed with a fixed test key (`android/test-signing/testmenu.jks`), so test builds install over each other and keep their data.

The screen tests compare reference images in `test/shots` and `test/goldens`, and those reference images are taken on CI rather than on a machine, so the rendering is the same every time.

## Version

1.7.2. The full history is in [CHANGELOG.md](CHANGELOG.md), and the same history is inside the app under Settings → عن التطبيق → سجل التغييرات. The version moves by the kind of change (major, minor, patch), and the name is the number alone with no build number in brackets. Android still needs an integer `versionCode`, so it is computed from that name in `android/app/build.gradle`: major × 1000000 + minor × 1000 + patch, which makes 1.7.0 = 1007000, 1.7.1 = 1007001 and 1.7.2 = 1007002. It is never typed in a second place.
