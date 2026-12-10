# 💳 محفظتي الذكية (Smart Bank & SMS Expense Tracker — Egypt)

[العربية](#العربية) | [English](#English)

## العربية
تطبيق Flutter لتتبع رسائل وإشعارات البنوك والمحافظ المصرية (`NBE`, `CIB`, `BM`, `QNB`, `VF-Cash`, `InstaPay`) مع قاعدة بيانات `SQLite`، وتوحيد الأرقام إلى الصيغة الغربية (`123`)، والنسخ الاحتياطي والاسترداد بصيغة `JSON`، مع الحفاظ على نفس التصميم الليلي والنهاري.

### أوامر الفحص والبناء
```bash
flutter pub get
flutter analyze
flutter build apk --release
```

### قراءة الرسائل وفهمها
- تحويل الأرقام العربية إلى الصيغة الغربية (`123`) قبل أي تحليل، فالرسالة اللي بتوصل بأرقام هندية بتتفهم زي غيرها.
- استخراج المبلغ وآخر أربعة أرقام للبطاقة والرصيد واسم التاجر من نص الرسالة.
- تحديد نوع العملية: إضافة (دخل أو استرداد) ولا خصم.
- استبعاد الضوضاء: رسائل كود التحقق والعمليات المرفوضة ما بتتحفظش كمعاملات، وبتظهر في تقرير الاختبار كرسائل مستبعدة.

### التصنيف التلقائي
- سبع فئات: تحويلات، دخل واسترداد، طعام وبقالة، فواتير واتصالات، مواصلات ووقود، تسوق واشتراكات، ومصاريف عامة.
- التصنيف بيتم من كلمات في نص الرسالة واسم التاجر، والتحويلات بتتعرف من إنستاباي وأرقام الموبايل.
- نفس التصنيف هو اللي بيبني تحليل المصاريف في الشاشة الرئيسية.

### منع التكرار
- نص الرسالة بيتسجل مرة واحدة بس، فلو نفس الرسالة اتقرأت من الصندوق ومن الإشعار بتتحسب معاملة واحدة.
- عدد الرسائل المكررة اللي اتمنعت بيظهر في تقرير الاختبار.

### ربط الحساب والرصيد
- كل معاملة بتتربط بالحساب الصح: بآخر أربعة أرقام، أو باسم المحفظة، أو بالحساب الوحيد لو مفيش غيره.
- لو الرسالة فيها رصيد، رصيد الحساب بيتظبط عليه بهامش تسامح بدل ما الخطأ يتراكم مع كل رسالة.

### الشاشة الرئيسية
- إجمالي الرصيد المتاح، وإجمالي الإضافة والخصم للشهر.
- دايرة نسب المصاريف الشهرية على الفئات، ومعاها مفتاح ألوان بالنسبة لكل فئة.
- قائمة أحدث المعاملات التلقائية بالتصنيف والمبلغ.

### المحفظة والبطاقات
- إضافة حساب أو بطاقة: البنك أو المحفظة (CIB، الأهلي، بنك مصر، QNB، فودافون كاش، إنستاباي)، ونوع الحساب (ائتمان، خصم مباشر، حساب بنكي، محفظة إلكترونية)، وآخر أربعة أرقام، والرصيد أو الحد الائتماني.
- كل حساب بيظهر كارت ثلاثي الأبعاد بتدرج لوني خاص بكل بنك، وبيعرض الرصيد أو الحد الائتماني المتاح.

### النسخ الاحتياطي والاسترداد
- تصدير كل الحسابات والمعاملات كـ`JSON` للحافظة بضغطة.
- استرداد من `JSON` ملصوق، مع منع التكرار وعدّ اللي اترجع فعلاً.

### الاختبارات والمحاكي
- اختبار إلزامي بألف رسالة: بيولّد ألف رسالة بنكية ويطلع تقرير بالإجمالي والصالح والمستبعد والجديد والمكرر وزمن التنفيذ.
- محاكي 14 سيناريو واقعي من رسائل البنوك، تشغيل فردي أو الكل مرة واحدة.
- زر مسح بيانات الاختبار بعد تأكيد.

### المزامنة والإشعارات
- مزامنة صندوق الرسائل: بيطلب إذن SMS، ويقرا آخر 50 رسالة، ويعالجها، ويقولك سجّل كام واحدة.
- متابعة إشعارات البنوك: بيسمع إشعارات تطبيقات الرسائل وإنستاباي بس، وأي إشعار منها بيدخل نفس مسار التحليل.

### الواجهة
- وضع ليلي ونهاري بضغطة، بنفس الهوية اللونية الأصلية.
- واجهة عربية بالكامل باتجاه RTL.
- مؤشر اتصال: «متصل» أو «يعمل أوفلاين»، والتخزين محلي في الحالتين، ومفيش أي رسالة ولا رصيد بيطلع من التليفون.

### دعم البنوك المصرية

التطبيق بيغطي **37 بنك** — العدد الرسمي للبنوك المرخّصة من البنك المركزي المصري، من قائمة البنك المركزي المنشورة في 23 أبريل 2026 (اتقرأت في 10 ديسمبر 2026).

#### أشهر 10 بنوك

- البنك الأهلي المصري (NBE)
- بنك مصر (Banque Misr)
- البنك التجاري الدولي — مصر (CIB)
- البنك العربي الأفريقي الدولي (AAIB)
- بنك قطر الوطني — مصر (QNB)
- بنك أبوظبي الأول — مصر (FABMISR)
- بنك القاهرة (Banque du Caire)
- بنك الإسكندرية (AlexBank)
- HSBC مصر
- مصرف أبوظبي الإسلامي — مصر (ADIB)

أكبر 3 بحصة الأصول من القطاع المصرفي بنهاية 2025: الأهلي 35.21٪، بنك مصر 16.31٪، CIB 5.95٪.
المصدر: قائمة First Bank لأكبر البنوك في الحصة السوقية للأصول بنهاية 2025 (1 يونيو 2026) — https://www.firstbankeg.com/44582

مهم: مفيش ترتيب مرقّم للعشرة (الأسماء بس) لأن المراكز 4 و7 و8 مش متأكدة من مصدر مستقل. متضيفش ترقيم من عندك.

## English
Flutter app for tracking Egyptian bank and digital wallet SMS/notifications (`NBE`, `CIB`, `BM`, `QNB`, `VF-Cash`, `InstaPay`) with local `SQLite` storage, `123` digit normalization, and `JSON` backup/restore while keeping the exact dark and light UI design.

### Setup & Build Commands
```bash
flutter pub get
flutter analyze
flutter build apk --release
```

### Reading and understanding messages
- Arabic numerals are normalized to Western digits (`123`) before any parsing, so a message that arrives with Hindi-Arabic digits reads like any other.
- The amount, the last four digits of the card, the balance and the merchant name are pulled out of the message text.
- The operation type is decided: credit (income or refund) or debit.
- Noise filter: verification codes and declined transactions are never saved as transactions, and they show up in the test report as filtered messages.

### Automatic categories
- Seven categories: transfers, income and refunds, food and groceries, bills and telecom, transport and fuel, shopping and subscriptions, and general spending.
- Categories come from keywords in the message text and the merchant name, and transfers are recognized from InstaPay and phone numbers.
- The same category builds the spending breakdown on the home screen.

### Duplicate protection
- A message body is stored once only, so the same SMS read from the inbox and from a notification counts as one transaction.
- The number of duplicates that were blocked shows in the test report.

### Account matching and balance
- Every transaction is matched to the right account: by last four digits, by wallet name, or by the only account when there is one.
- When the message carries a balance, the account balance is set to it within a tolerance instead of letting the error drift with every message.

### Home screen
- Total available balance, and the month's total credit and debit.
- A ring chart of the month's spending by category, with a color legend showing each category's share.
- A list of the latest automatic transactions with category and amount.

### Wallet and cards
- Add an account or card: the bank or wallet (CIB, NBE, Banque Misr, QNB, Vodafone Cash, InstaPay), the account type (credit card, debit card, bank account, e-wallet), the last four digits, and the balance or credit limit.
- Every account shows as a 3D card with its own bank gradient, displaying the balance or the available credit limit.

### Backup and restore
- Export all accounts and transactions as `JSON` to the clipboard in one tap.
- Restore from pasted `JSON`, with duplicate protection and a count of what actually came back.

### Tests and simulator
- A mandatory 1000-message test: generates a thousand bank messages and reports total, valid, filtered, newly saved, duplicates and elapsed time.
- A simulator with 14 realistic bank SMS scenarios, run one at a time or all at once.
- A clear-test-data button behind a confirmation.

### Sync and notifications
- Inbox sync: asks for SMS permission, reads the 50 most recent messages, processes them, and reports how many were saved.
- Bank app notification tracking: listens to notifications from the messaging apps and InstaPay only, and every one of them goes down the same parsing path.

### Interface
- Dark and light mode in one tap, with the original color identity.
- A fully Arabic interface with RTL layout.
- A connection indicator: "online" or "works offline", with local storage either way, and no message or balance ever leaves the phone.

---

الكلاسات الأساسية في `lib/main.dart`: `EgyptSmsParser` لتحليل الرسائل، `DatabaseService` للتخزين والنسخ الاحتياطي والاختبار، `NotificationTrackerService` لإشعارات البنوك، `CategoryRingPainter` لدايرة المصاريف، و`SmartBankTrackerApp` و`DashboardScreen` للواجهة. / The core classes in `lib/main.dart`: `EgyptSmsParser` for parsing, `DatabaseService` for storage, backup and tests, `NotificationTrackerService` for bank notifications, `CategoryRingPainter` for the spending ring, and `SmartBankTrackerApp` and `DashboardScreen` for the interface.

