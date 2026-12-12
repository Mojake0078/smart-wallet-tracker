# 💳 محفظتي الذكية

تطبيق أندرويد بيقرا رسائل البنوك والمحافظ المصرية ويحوّلها لمعاملات مفهومة: صرفت كام، فين، ورصيدك بقى كام بعدها. الواجهة عربية بالكامل من اليمين للشمال، بوضع ليلي ونهاري، وكل بياناتك على تليفونك.

النسخة الحالية: **1.5.0 (6)**.

## التطبيق بيعمل إيه

- يقرا رسالة البنك أو المحفظة ويستخرج منها المبلغ والتاجر وآخر أربعة أرقام والرصيد اللي بعد العملية.
- يعرف نوع العملية: خصم، إيداع، استرداد، أو تحويل بين حساباتك.
- يحسب رصيد كل حساب من الحركات اللي بتتسجل عليه.
- يجمع المصروف بالشهر وبالتصنيف، ويقارن الشهور جنب بعض.
- يخليك تعدّل اسم التاجر أو نوع العملية أو الحساب، وتحدد المعاملات اللي لسه من غير حساب بإيدك.
- يزامن الرسائل القديمة مع حساباتك بعد ما تظبطها، ويوريك اللي هيتغيّر قبل ما تحفظ.
- يعرض رسائل محتاجة مراجعة — اللي مقدرناش نقراها — عشان تسجّلها أو تتجاهلها.
- يفلتر المعاملات بالحساب، وفيه «من غير حساب» لللي لسه محتاج تحديد.
- يقفل التطبيق بالبصمة أو رقم سر الجهاز، والأرقام مش بتبان في صورة التطبيقات الأخيرة.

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

الملف الناتج في `build/app/outputs/flutter-apk/app-release.apk`. ولحد ما مفتاح النشر يتحط، البناء بيوقّع بمفتاح الـdebug، فأي نسخة جديدة مش هتركب فوق اللي قبلها من غير ما تشيلها الأول.

اختبارات الشاشات بتقارن صور مرجعية في `test/shots` و`test/goldens`، والصور المرجعية بتتاخد من تشغيل CI مش من جهاز، عشان الرسم يبقى واحد في كل مرة.

## النسخة

1.5.0 (6). السجل الكامل في [CHANGELOG.md](CHANGELOG.md)، ونفس السجل جوه التطبيق في الإعدادات ← عن التطبيق ← سجل التغييرات.

---

# Smart Wallet (محفظتي الذكية)

An Android app that reads Egyptian bank and wallet SMS and turns each message into a transaction: how much you spent, where, and what the balance became after it. The interface is Arabic and right to left, with a dark and a light theme, and all your data stays on your phone.

Current version: **1.5.0 (6)**.

## What the app does

- Reads a bank or wallet message and extracts the amount, the merchant, the last four digits, and the balance after the operation.
- Works out the kind of movement: debit, credit, refund, or a transfer between your own accounts.
- Keeps each account's balance from the movements recorded on it.
- Groups spending by month and by category, and compares months side by side.
- Lets you edit a transaction's merchant, type or account, and assign the transactions that still have no account by hand.
- Syncs old messages onto your accounts once you have set them up, and shows what will change before you save.
- Lists the messages it could not read, so you can record them as a transaction or dismiss them.
- Filters the transaction list by account, with a «من غير حساب» filter for the ones still unassigned.
- Locks the app behind the device fingerprint or passcode, and keeps the figures out of the recent-apps preview.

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

The output is `build/app/outputs/flutter-apk/app-release.apk`. Until a release key is added, the build is signed with the debug key, so a new build will not install over the previous one without uninstalling it first.

The screen tests compare reference images in `test/shots` and `test/goldens`, and those reference images are taken on CI rather than on a machine, so the rendering is the same every time.

## Version

1.5.0 (6). The full history is in [CHANGELOG.md](CHANGELOG.md), and the same history is inside the app under Settings → عن التطبيق → سجل التغييرات.
