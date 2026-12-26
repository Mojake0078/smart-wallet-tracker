# 💳 محفظتي الذكية

تطبيق أندرويد بيقرا رسائل البنوك والمحافظ المصرية ويحوّلها لمعاملات مفهومة: صرفت كام، فين، ورصيدك بقى كام بعدها. الواجهة عربية بالكامل من اليمين للشمال، بأربعة ثيمات: فاتح دافئ وفاتح بارد وغامق تحليلي وكحلي ليلي، وكل بياناتك على تليفونك.

النسخة الحالية: **2.1.2**.

نظام تصميم واحد بأربعة ثيمات: فاتح دافئ، فاتح بارد، غامق تحليلي، وكحلي ليلي — نفس المكونات والمسافات والزوايا، واللون بس اللي يتغير.

## التطبيق بيعمل إيه

- يقرا رسالة البنك أو المحفظة ويستخرج منها المبلغ والتاجر وآخر أربعة أرقام والرصيد اللي بعد العملية، ويسيب اللي مش حركة (زي رسالة كود التحقق).
- يعرف نوع العملية: خصم، إيداع، استرداد، أو تحويل بين حساباتك.
- قايمة كلمات هي اللي بتقرر الرسالة دي حركة مالية ولا لأ: كلمات جاهزة عربي وإنجليزي في خمس مجموعات — دخل، مصروف، «مش فلوس» (كود تحقق وإعلان)، «ما تمتش» (عملية مرفوضة)، وشرطية للرصيد والعروض بتلغي الرسالة بس لما ميكونش فيها حركة. كلمتك أقوى من الجاهزة، والأطول أقوى من الأقصر.
- الكلمة ما بتنشئش حساب: لو الحساب اللي الكلمة بتشاور عليه مش موجود أو مقفول، الحركة بتتسجل من غير حساب وبتظهر في «معاملات من غير حساب». وشحن المحفظة من حساب عندك حركة واحدة بين حسابين: ناقصة من اللي خرجت منه وزايدة في المحفظة، ومش داخلة في المصروف.
- شاشة «قايمة الكلمات» في الإعدادات: كل كلمة ومعناها والحساب اللي بتروح عليه، تضيف كلمة من عندك أو تشيل واحدة، وكلمة جاهزة يتغيّر معناها لما تضيفها إنت بمعناك. شيل كلمة مابيمسحش أي معاملة: الحركات اللي اتقبلت بيها بتفضل بمبالغها وبتظهر في «رسايل اتشالت من الكلمات» تحت القايمة.
- يعرض كل معاملة على كارت شكله زي رسالة البنك: لوجو البنك نفسه، والمبلغ، والتاجر والتاريخ وآخر أربعة أرقام، والرسالة الأصلية زي ما البنك بعتها (بأربع سطور). ولو الحساب كارت ائتمان بيظهر «المستحق على الكارت» (المديونية) والحد الائتماني المسجّل في سطر تحته.
- اللوجوهات: ٤٣ علامة بأسماء الدومين، كل واحدة بنسختها اللي البنك بينشرها في الوضعين، وكل صورة مقيس عليها التضاد قبل ما تدخل، والبلاطة من الثيم. والبنك اللي مالهوش علامة موثقة بيظهر باسمه بس.
- يحسب رصيد كل حساب من الحركات اللي بتتسجل عليه، ويجمع المصروف بالشهر وبالتصنيف، ويقارن الشهور جنب بعض.
- شاشة إضافة الحساب: بتختار النوع (خمسة أنواع)، وتكتب الرصيد، أو اللي على الكارت مع الحد الائتماني، وأكتر من كتابة للحساب (آخر أربعة أرقام) كلها بتتطابق. والكارت اللي مالهوش حد مسجّل بيقول «حدد الحد الائتماني» من فوقه لحد ما يتسجل.
- المحفظة بتتعرف برقمها، والرقم اللي بتكتبه بيتحفظ بآخر أربع خانات.
- يخليك تعدّل اسم التاجر أو نوع العملية أو الحساب أو التصنيف، والتصنيف اللي تختاره بيتحفظ كقاعدة للرسايل الجاية من نفس المتجر.
- يحتفظ بميزانية شهرية لكل تصنيف، وبيقولك كام واحدة عدّت الحد.
- يقرا رسايلك ويقترح اشتراكات متكررة، وتثبّتها أو تتجاهلها. والخصم اللي بيوصل من متجر اشتراك مثبّت بيتسجل كخصم اشتراك مرة واحدة، ولو المبلغ اتغيّر بيتعلّم كده من غير ما يغيّر مبلغ الاشتراك.
- تذكير قبل التجديد: إشعار الساعة ٩ الصبح قبل الخصم بعدد أيام بتحدده، والإذن بيتطلب ساعتها مش عند فتح التطبيق.
- صفحة «الاشتراكات والأقساط»: تاب «أقساط» بإجمالي القسط الشهري والتوقّع والقسط الجاي وقايمة الخطط، وتاب «اشتراكات»، وتفاصيل الخطة بسجل دفعاتها وتذكير قبل كل قسط. و«خطة جديدة» بطريقتين: القسط والعدد، أو المبلغ والفائدة. وجهات التقسيط بتتختار من شبكة بعلاماتها.
- التحليلات بفترة تختارها: اليوم، أمس، هذا الأسبوع، الأسبوع الماضي، هذا الشهر، الشهر الماضي. الهيدر والحلقة والترتيب بيتبعوا الفترة، وأول الأسبوع السبت.
- قسم «الالتزامات والرصيد» في التحليلات: الفواتير والاشتراكات في قايمة واحدة، توقع رصيدك من أرصدتك ومتوسط صرفك الفعلي، وتقويم شهري للالتزامات بمفتاح ألوان، والمتأخر بيظهر على خلية النهاردة مهما كان شهره.
- يعرض رسائل محتاجة مراجعة — اللي مقدرناش نقراها — عشان تسجّلها أو تتجاهلها بسبب مكتوب. والرسالة اللي بتطابق أكتر من حساب بتتعرض باختيار متعدد وتحذير إن اختيار اتنين معناه إن المبلغ هيتحسب مرتين.
- يزامن الرسائل القديمة مع حساباتك بعد ما تظبطها، ويوريك اللي هيتغيّر قبل ما تحفظ، وبعدها بيقول اللي حصل بالأرقام: كام رسالة اتطابقت، وليه الباقي ماتطابقش، وأي بنك وآخر أرقام ناقصلك حسابه. وفيه «إعادة قراءة» للرسائل المحفوظة بعد أي تحسين في القراءة.
- يفلتر المعاملات بالحساب، وفيه «من غير حساب» لللي لسه محتاج تحديد، مع ترتيب وترقيم صفحات.
- يقفل التطبيق بالبصمة أو رقم سر الجهاز، والأرقام مش بتبان في صورة التطبيقات الأخيرة.
- حذف الحساب بيسيب معاملاته: بتفضل موجودة من غير حساب وبتفضل في مجاميع الصرف والدخل لحد ما تربطها بحساب تاني.
- بيطلب إذن قراءة الرسايل مرة واحدة في أول فتح، وطول ما الإذن ناقص صف في الرئيسية بيقول إن الرسايل مش بتتقرا وبيوصلّك لمكانه في إعدادات النظام.
- تقرير شهري: صفحة فيها إجمالي الدخل والمصروف وأكبر فئات الصرف ومقارنة بالشهر اللي فات، وزرارين مشاركة بكلام الكارت.
- نسخة احتياطية أسبوعية تلقائية لملف على تليفونك في مجلد التنزيلات، بسويتش تشغيل وإيقاف، و«آخر نسخة» بتاريخها، و«نسخة الآن». النسخة التلقائية متاحة من أندرويد ١٠ وأحدث.
- أول فتح بيسأل اسمك مرة واحدة والتحية بقت بالاسم، وتغيّره من الإعدادات.
- شاشة «الجديد في هذا الإصدار» بعد كل تحديث، وبتتفتح في أي وقت من الإعدادات ← عن التطبيق. وسجل التغييرات جوه التطبيق بيتقرا من `CHANGELOG.md` نفسه، فمفيش نصين مختلفين.
- في نسخة الاختبار بس (زي اللي بتتبني للمراجعة): «قائمة الاختبار اليدوي»، و«مُحاكي الرسائل البنكية» بـ14 سيناريو، و«اختبار إلزامي لـ1000 رسالة».

## الصفحات

- **الرئيسية**: إجمالي الرصيد المتاح، الإضافة والخصم، كارت الأقساط، صف الإذن لما الرسايل مش بتتقرا، بطاقاتك وحساباتك، وأحدث المعاملات التلقائية مع التصفية والترتيب.
- **التحليلات**: شريط الفترة (من اليوم للشهر الماضي) وتحليل المصاريف بالحلقة والترتيب، ملخص الميزانيات، ملخص الاشتراكات، وقسم «الالتزامات والرصيد» اللي بيفتح الفواتير والاشتراكات وتوقع الرصيد وتقويم الالتزامات.
- **الإعدادات**: المظهر واللغة؛ بياناتك (النسخة الاحتياطية والاسترداد، استيراد من الرسايل القديمة، مزامنة الحسابات، معاملات من غير حساب، قواعد التصنيف، قايمة الكلمات، رسايل محتاجة مراجعة، تصدير الرسايل الخام، إعادة قراءة كل الرسائل، مسح كل الرسائل، ومعاملات المحاكاة في نسخة الاختبار)؛ القفل والخصوصية؛ المساعدة (اتصل بينا، سجل الأعطال)؛ عن التطبيق (سجل التغييرات، «الجديد في هذا الإصدار»)؛ و«الاختبار» في نسخة الاختبار بس.
- **الاشتراكات والأقساط**: التابين وتفاصيل الخطة وشاشة «خطة جديدة» ومنتقي جهات التقسيط.

## بيقرا من فين

من رسائل البنوك والمحافظ اللي بتوصل على تليفونك، بقراءة مباشرة من صندوق الرسائل بالإذن اللي بتديه للتطبيق. الإذن بيتطلب مرة واحدة في أول فتح، ولو رفضته نهائي الصف اللي في الرئيسية بيوديك لمكانه في إعدادات النظام. مفيش سيرفر ومفيش حساب على الإنترنت.

## بيتخزن إيه وفين

- كل حاجة في قاعدة بيانات SQLite محلية جوه التطبيق، على التليفون بس.
- مفيش رفع لأي سيرفر ولا نسخة على السحابة.
- النسخة الاحتياطية ملف JSON: التطبيق بيطلع نسخة أسبوعية تلقائية في مجلد التنزيلات (بسويتش إيقاف)، وتقدر تطلع نسخة بنفسك من الإعدادات ← بياناتك وتحتفظ بيها فين ما تحب وترجّعها من نفس المكان.
- سجل الأعطال بيتخزن محلي كمان، من غير أرقام حسابات ولا مبالغ ولا نص رسائل. ومفيش حاجة بتتبعت لوحدها: لو حبيت تشارك السجل، التطبيق بيجهّز الملف وإنت اللي بتختار تبعته فين.

## إزاي تبنيه

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

الملف الناتج في `build/app/outputs/flutter-apk/app-release.apk`. البناء العادي بيوقّع بمفتاح الـdebug لحد ما مفتاح النشر يتحط، فأي نسخة جديدة مش هتركب فوق اللي قبلها من غير ما تشيلها الأول. ونسخة الاختبار اللي بتتبني بـ`--dart-define=SHOW_TEST_MENU=true` بتوقّع بمفتاح اختبار ثابت (`android/test-signing/testmenu.jks`)، فنسخ الاختبار بتركب فوق بعضها وبياناتها بتفضل.

## النسخة

2.0.0. السجل الكامل في [CHANGELOG.md](CHANGELOG.md)، ونفس السجل جوه التطبيق في الإعدادات ← عن التطبيق ← سجل التغييرات، ونفسه شاشة «الجديد في هذا الإصدار» بعد كل تحديث. رقم النسخة بيتحرك حسب نوع التغيير (major/minor/patch)، والاسم هو الرقم لوحده من غير رقم بناء في أقواس. أندرويد لسه محتاج `versionCode` رقم صحيح، فبيتحسب في `android/app/build.gradle` من نفس الاسم: major × 1000000 + minor × 1000 + patch — يعني 1.7.0 = 1007000 و1.7.1 = 1007001 و1.8.0 = 1008000 و1.9.0 = 1009000 و1.9.1 = 1009001 و1.10.0 = 1010000 و1.11.0 = 1011000 و1.11.1 = 1011001 و1.12.0 = 1012000 و1.13.0 = 1013000 و1.14.0 = 1014000 و1.15.0 = 1015000 و1.15.1 = 1015001 و1.16.0 = 1016000 و1.17.0 = 1017000 و1.17.1 = 1017001 و1.17.2 = 1017002 و1.18.0 = 1018000 و2.0.0 = 2000000 و2.0.1 = 2000001 و2.1.0 = 2001000 و2.1.1 = 2001001 و2.1.2 = 2001002 — ومش مكتوب في مكان تاني.

---

# Smart Wallet (محفظتي الذكية)

An Android app that reads Egyptian bank and wallet SMS and turns each message into a transaction: how much you spent, where, and what the balance became after it. The interface is Arabic and right to left, with four themes — warm light, cool light, analytical dark, and navy night — and all your data stays on your phone.

Current version: **2.1.2**.

One design system with four themes: warm light, cool light, analytical dark, and navy night — the same components, spacing and radii; only the colour changes.

## What the app does

- Reads a bank or wallet message and extracts the amount, the merchant, the last four digits, and the balance after the operation, and ignores messages that are not a movement (a verification code, for example).
- Works out the kind of movement: debit, credit, refund, or a transfer between your own accounts.
- A keyword list decides whether a message is a money movement at all: built-in Arabic and English words in five groups, income, expense, «مش فلوس» (a verification code or an advert), «ما تمتش» (a declined operation), and conditional words for balance notices and offers that only drop a message when it carries no movement. Your own word beats a built-in one, and the longer word beats the shorter.
- A keyword never creates an account: if the account a word points at is missing or closed, the movement is recorded with no account and appears in «معاملات من غير حساب». A wallet top-up from an account you hold is one movement between two accounts, out of the one it left and into the wallet, and is not counted as spending.
- The «قايمة الكلمات» screen in Settings: every word with its meaning and the account it goes to, your own word added or removed, and a built-in word's meaning changed by adding it with yours. Removing a word deletes no transaction: the movements it accepted stay with their amounts and appear under «رسايل اتشالت من الكلمات» below the list.
- Draws each transaction as a card that reads like the bank's own message: the bank's real logo, the amount, the merchant, the date and the last four digits, and the original message in up to four lines. On a credit card the figure reads «المستحق على الكارت», the debt, with the recorded credit limit on a line beneath it.
- The logos: 43 marks named by domain, each in the version its brand publishes for each theme, every image measured for contrast before it goes in, on a plate from the theme. A bank with no verified mark shows its name alone.
- Keeps each account's balance from the movements recorded on it, groups spending by month and by category, and compares months side by side.
- The add-account sheet: pick the type (five of them), enter a balance, or what is owed on a card with its credit limit, and record more than one writing (last four digits) for the account, all of which match. A card with no recorded limit says «حدد الحد الائتماني» above it until one is entered.
- A wallet is identified by its number, and the number you type is stored as its last four digits.
- Lets you edit a transaction's merchant, type, account or category, and remembers the category you chose as a rule for later messages from the same merchant.
- Keeps a monthly budget per category and tells you how many have gone over.
- Reads your messages and suggests recurring subscriptions for you to pin or dismiss. A charge that arrives from a pinned subscription's shop is recorded once as a subscription charge, and if the amount changed it is flagged without changing the subscription's own amount.
- A renewal reminder: a notification at 9 am, the number of days before the charge that you choose, with the permission asked at that moment rather than at launch.
- The «الاشتراكات والأقساط» page: an «أقساط» tab with the monthly instalment total, the forecast, the next instalment and the plan list, an «اشتراكات» tab, a plan detail with its payment log and a reminder before each instalment, and «خطة جديدة» in two modes: instalment and months, or amount and rate. Instalment providers are picked from a grid with their marks.
- Analytics over the period you pick: today, yesterday, this week, last week, this month, last month. The header, the ring and the ranking follow it, and the week starts on Saturday.
- An «الالتزامات والرصيد» section in analytics: bills and subscriptions in one list, a balance forecast built from your account balances and your actual average spending, and a monthly obligations calendar with a colour key, where an overdue item shows on today's cell whatever month it fell in.
- Lists the messages it could not read, so you can record them as a transaction or dismiss them with a recorded reason. A message that matches more than one account is shown with a multiple choice and a warning that picking two counts the amount twice.
- Syncs old messages onto your accounts once you have set them up, shows what will change before you save, and afterwards says what happened in numbers: how many messages matched, why the rest did not, and which bank and last digits you are missing an account for. It can also re-read the stored messages after a parsing improvement.
- Filters the transaction list by account, with a «من غير حساب» filter for the ones still unassigned, plus sorting and paging.
- Locks the app behind the device fingerprint or passcode, and keeps the figures out of the recent-apps preview.
- Deleting an account keeps its transactions: they stay, unassigned, and stay counted in the spending and income totals until you attach them to another account.
- Asks for the message permission once, on first launch, and while it is missing a row on the home screen says the messages are not being read and takes you to where the permission lives in system settings.
- A monthly report page with total income and spending, your biggest spending categories and a comparison with the previous month, plus two share buttons in the card's own wording.
- A weekly automatic backup file on your phone in the Downloads folder, with an on/off switch, a «آخر نسخة» line with its date, and «نسخة الآن». Automatic backup is available on Android 10 and newer.
- The first launch asks your name once, the greeting uses it, and you can change it from Settings.
- A «الجديد في هذا الإصدار» screen after each update, openable at any time from Settings → عن التطبيق. The in-app changelog is read from `CHANGELOG.md` itself, so there are never two versions of the text.
- In a test build only (the ones built for review): «قائمة الاختبار اليدوي», «مُحاكي الرسائل البنكية» with 14 scenarios, and «اختبار إلزامي لـ1000 رسالة».

## Screens

- **الرئيسية**: total available balance, income and expense, the instalments card, the permission row while messages are not being read, your cards and accounts, and the latest automatic transactions with filtering and sorting.
- **التحليلات**: the period bar (today through last month) with the spending ring and ranking, the budget summary, the subscription summary, and the «الالتزامات والرصيد» section that opens bills and subscriptions, the balance forecast and the obligations calendar.
- **الإعدادات**: appearance and language; your data (backup and restore, import from old messages, account sync, transactions with no account, category rules, the keyword list, messages needing review, export of raw messages, re-reading every message, clearing every message, and simulated transactions in a test build); lock and privacy; help (contact us, crash log); about (the changelog, «الجديد في هذا الإصدار»); and «الاختبار» in a test build only.
- **الاشتراكات والأقساط**: the two tabs, the plan detail, «خطة جديدة», and the instalment provider picker.

## What it reads

Bank and wallet SMS that arrive on your phone, read directly from the phone's message inbox with the permission you grant. The permission is asked for once, on first launch, and if you refuse it for good the row on the home screen takes you to where it lives in system settings. There is no server and no online account.

## What is stored, and where

- Everything lives in a local SQLite database inside the app, on the phone only.
- Nothing is uploaded to a server, and there is no copy in the cloud.
- The backup is a JSON file: the app writes a weekly automatic copy to the Downloads folder (with an off switch), and you can also export one yourself from Settings → بياناتك, keep it wherever you like, and restore from the same place.
- The crash log is stored locally too, with no account numbers, no amounts and no message text. Nothing is sent on its own: if you want to share the log, the app prepares the file and you choose where it goes.

## How to build it

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The output is `build/app/outputs/flutter-apk/app-release.apk`. The ordinary build is signed with the debug key until a release key is added, so a new build will not install over the previous one without uninstalling it first. The test build, made with `--dart-define=SHOW_TEST_MENU=true`, is signed with a fixed test key (`android/test-signing/testmenu.jks`), so test builds install over each other and keep their data.

## Version

2.0.0. The full history is in [CHANGELOG.md](CHANGELOG.md), the same history is inside the app under Settings → عن التطبيق → سجل التغييرات, and the same text is the «الجديد في هذا الإصدار» screen after each update. The version moves by the kind of change (major, minor, patch), and the name is the number alone with no build number in brackets. Android still needs an integer `versionCode`, so it is computed from that name in `android/app/build.gradle`: major × 1000000 + minor × 1000 + patch, which makes 1.7.0 = 1007000, 1.7.1 = 1007001 and 1.8.0 = 1008000, 1.9.0 = 1009000, 1.9.1 = 1009001, 1.10.0 = 1010000, 1.11.0 = 1011000, 1.11.1 = 1011001, 1.12.0 = 1012000, 1.13.0 = 1013000, 1.14.0 = 1014000, 1.15.0 = 1015000, 1.15.1 = 1015001, 1.16.0 = 1016000, 1.17.0 = 1017000, 1.17.1 = 1017001, 1.17.2 = 1017002, 1.18.0 = 1018000, 2.0.0 = 2000000, 2.0.1 = 2000001, 2.1.0 = 2001000, 2.1.1 = 2001001, 2.1.2 = 2001002. It is never typed in a second place.
