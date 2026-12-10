# 💳 محفظتي الذكية (Smart Bank & SMS Expense Tracker — Egypt)

تطبيق Flutter لتتبع رسائل وإشعارات البنوك والمحافظ المصرية (NBE، CIB، BM، QNB، VF-Cash، InstaPay) مع قاعدة بيانات محلية SQLite، وتوحيد الأرقام إلى الصيغة الغربية (123)، والنسخ الاحتياطي والاسترداد بصيغة JSON. الواجهة عربية بالكامل باتجاه RTL، مع وضعين ليلي ونهاري.

**هذا الملف يجمع وصف التطبيق ومميزاته، وأوامر التشغيل والاختبار، وتقرير الإصلاحات التقنية والتحقق من الجودة في مكان واحد.**

[العربية](#العربية) | [English](#english)

---

# العربية

## 1. المميزات والوظائف

### قراءة الرسائل وفهمها
- تحويل الأرقام العربية والفارسية إلى الصيغة الغربية (123) قبل التحليل.
- استخراج المبلغ وآخر أربعة أرقام للبطاقة والرصيد واسم التاجر من نص الرسالة.
- تحديد نوع العملية: إضافة (دخل أو استرداد) أو خصم.
- استبعاد رسائل أكواد التحقق والعمليات المرفوضة من سجل المعاملات.

### التصنيف التلقائي
- سبع فئات: تحويلات، دخل واسترداد، طعام وبقالة، فواتير واتصالات، مواصلات ووقود، تسوق واشتراكات، ومصاريف عامة.
- التصنيف يعتمد على كلمات في نص الرسالة واسم التاجر، مع التعرف على التحويلات من إنستاباي وأرقام الموبايل.
- نفس التصنيف يُستخدم في تحليل المصروفات على الشاشة الرئيسية.

### الشاشة الرئيسية
- إجمالي الرصيد المتاح، وإجمالي الإضافة والخصم للشهر.
- رسم دائري لنسب المصروفات الشهرية حسب الفئة مع مفتاح ألوان.
- أحدث المعاملات التلقائية مع التصنيف والمبلغ.

### المحفظة والبطاقات
- إضافة حساب أو بطاقة وتحديد البنك أو المحفظة (CIB، الأهلي، بنك مصر، QNB، فودافون كاش، إنستاباي).
- تحديد نوع الحساب: ائتمان، خصم مباشر، حساب بنكي، أو محفظة إلكترونية.
- إدخال آخر أربعة أرقام والرصيد أو الحد الائتماني.
- عرض الحسابات في بطاقات بتدرجات لونية مميزة، مع إظهار الرصيد أو الائتمان المتاح.

### منع التكرار وربط الحساب
- منع تكرار الرسائل التي تصل من صندوق الرسائل والإشعارات في وقت متقارب.
- ربط المعاملة بالحساب بناءً على البنك وآخر أربعة أرقام عند وجود تطابق واضح.
- عدم تعديل أي رصيد إذا كان الحساب غير معروف أو المطابقة ملتبسة.

### النسخ الاحتياطي والاسترداد
- تصدير الحسابات والمعاملات بصيغة JSON إلى الحافظة.
- استرداد البيانات من نص JSON، مع منع التكرار وإظهار عدد السجلات التي استُعيدت فعليًا.

### الاختبارات والمحاكي
- اختبار ألف رسالة بنكية يعرض الإجمالي والصالح والمستبعد والجديد والمكرر وزمن التنفيذ.
- محاكي يتضمن 14 سيناريو واقعيًا لرسائل البنوك، ويمكن تشغيل سيناريو منفرد أو جميع السيناريوهات.
- مسح بيانات الاختبار بعد التأكيد.

### المزامنة والإشعارات
- مزامنة صندوق الرسائل بعد طلب إذن SMS، وقراءة آخر 50 رسالة ومعالجتها.
- متابعة إشعارات تطبيقات الرسائل وإنستاباي وإرسالها إلى مسار التحليل نفسه.

### الواجهة والخصوصية
- وضع ليلي ونهاري.
- واجهة عربية بالكامل باتجاه RTL.
- مؤشر يوضح حالة الاتصال أو العمل دون اتصال.
- التخزين محلي على الجهاز؛ لا تُرسل الرسائل أو الأرصدة إلى خادم ضمن مسار التخزين الموضح في التطبيق.

## 2. تقرير الإصلاحات التقنية

### سلامة البيانات المالية والمعاملات الذرية
- أصبحت عملية فحص التكرار، وإضافة المعاملة، ومطابقة الحساب، وتحديث الرصيد ضمن معاملة واحدة في SQLite.
- يمنع ذلك ترك قاعدة البيانات في حالة جزئية إذا فشلت إحدى خطوات المعالجة.

### مطابقة الحسابات البنكية
- أزيل افتراض أن آخر أربعة أرقام للحساب فريدة على مستوى جميع البنوك.
- تتم المطابقة باستخدام هوية البنك وآخر أربعة أرقام مع فحص الحسابات المرشحة.
- إذا لم توجد مطابقة واضحة أو ظهرت أكثر من نتيجة محتملة، لا يتم تعديل رصيد أي حساب.
- تمت تغطية اختصارات بنكية مثل CIB وBM، وتجنب أسلوب الاستبدال الذي قد يمحو بيانات حساب موجود.

### الفصل بين الرصيد النقدي والائتمان
- تم الفصل بين newAvailableCredit وnewBalance.
- كلمة «المتاح» في رسالة البطاقة الائتمانية تُعامل كائتمان متاح، ولا تُسجل كرصد نقدي للحساب.
- أُضيفت اختبارات للتحقق من الفصل بين الرصيد والحد الائتماني.

### منع التكرار
- أصبح مفتاح منع التكرار يعتمد على المرسل وتوقيت الحدث، وليس نص الرسالة وحده.
- نافذة منع التكرار للرسائل المتطابقة مرتبطة بالمرسل والوقت (90 ثانية).
- للسجلات القديمة التي لا تتوفر لها بيانات المرسل، يوجد مسار احتياطي محافظ يعتمد على تطابق نص الرسالة بالكامل.

### استقبال رسائل SMS واستيرادها
- يستقبل Android الرسائل في ملف JSONL داخل مساحة التطبيق الخاصة.
- يستخدم الاستيراد آلية أخذ وتأكيد: تُنقل الرسائل إلى قائمة انتظار مؤقتة، ولا يُؤكد إتمامها إلا بعد معالجة الدفعة.
- إذا توقفت العملية قبل التأكيد، يمكن إعادة محاولة استيراد الرسائل.
- يتم تجاوز الصفوف التالفة أو غير القابلة للقراءة بدلًا من تعطيل الدفعة كلها.
- يحتفظ مسار المعالجة ببيانات المرسل ووقت الاستلام الأصلي لدعم المطابقة ومنع التكرار وسجل العمليات.

### النسخ الاحتياطي والاستعادة
- عند استعادة نسخة احتياطية، تُنشأ خريطة بين معرّفات الحسابات القديمة والحالية.
- تُربط المعاملات المستعادة بمعرّفات الحسابات الحالية المقابلة.
- يتم الحفاظ على بيانات مصدر الرسالة وتوقيتها ومفتاح منع التكرار.

## 3. الاختبارات والتحقق من الجودة

- نجحت الاختبارات المركزة الخاصة بمحلل الرسائل وسلامة البيانات المالية في آخر تشغيل CI تم توثيقه.
- نجحت مجموعة اختبارات Flutter الكاملة في آخر تشغيل CI تم توثيقه.
- نجح بناء Android Release ورفع ملف APK كـArtifact في ذلك التشغيل.
- تشمل التغطية حالات تكرار آخر أربعة أرقام في بنوك مختلفة، والتمييز بين الرصيد والائتمان المتاح، والأرقام العربية/الفارسية، ورسائل متطابقة من مرسلين مختلفين.

> **حالة التحقق:** اختبار المحاكي الذي يؤكد تثبيت التطبيق وتشغيله وتدفق استيراد SMS لم يحصل بعد على اعتماد نهائي موثق. لذلك لا يُعد نجاح الاختبارات أو بناء APK اعتمادًا للاستخدام المالي الفعلي.

## 4. الأثر المتوقع للمستخدم

- تقليل احتمال تسجيل المعاملة نفسها أكثر من مرة.
- تقليل احتمال إسناد معاملة إلى حساب غير صحيح عند تشابه أرقام الحسابات بين البنوك.
- عدم تغيير الأرصدة عند غموض الحساب.
- فصل الرصيد النقدي عن الائتمان المتاح.
- استيراد أكثر تحمّلًا لانقطاع المعالجة أو وجود رسالة تالفة.
- استعادة أدق لارتباط المعاملات بالحسابات.

## 5. حدود التقرير وما قبل الاعتماد

هذا التقرير يوثق الوظائف والتغييرات والاختبارات المذكورة، ولا يثبت أن جميع البنوك مدعومة بالكامل أو أن التطبيق معتمد ماليًا. قبل الاعتماد على البيانات الفعلية، يلزم إكمال اختبار المحاكي ومراجعة سجلاته ولقطاته، ثم إجراء اختبار عملي مضبوط على جهاز Android فعلي والتحقق من صحة الرسائل والأرصدة ومنع التكرار.

## 6. أوامر الإعداد والفحص والبناء

~~~bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
~~~

---

# English

## 1. Features

### SMS parsing
- Normalize Arabic and Persian numerals to Western digits (123) before parsing.
- Extract transaction amount, card last four digits, balance, and merchant name from message text.
- Identify credits (income or refunds) and debits.
- Filter verification-code and declined-transaction messages out of the transaction history.

### Automatic categorization
- Seven categories: transfers, income and refunds, food and groceries, bills and telecom, transport and fuel, shopping and subscriptions, and general spending.
- Categories are based on message and merchant keywords; transfers are recognized from InstaPay and phone numbers.
- The same categories power the spending analysis on the home screen.

### Home screen
- Total available balance and monthly credit/debit totals.
- A monthly spending ring chart by category with a color legend.
- Latest automatically detected transactions with category and amount.

### Wallet and cards
- Add an account or card and select a bank or wallet (CIB, NBE, Banque Misr, QNB, Vodafone Cash, InstaPay).
- Select the account type: credit card, debit card, bank account, or e-wallet.
- Enter the last four digits and the balance or credit limit.
- View accounts as gradient-styled cards showing the balance or available credit.

### Duplicate protection and account matching
- Prevent the same transaction from being imported from both the SMS inbox and notifications within a short time window.
- Match a transaction to an account using bank identity and last four digits when the match is unambiguous.
- Do not change any account balance when the account is unknown or the match is ambiguous.

### Backup and restore
- Export accounts and transactions as JSON to the clipboard.
- Restore from pasted JSON, with duplicate protection and a count of records actually restored.

### Tests and simulator
- A 1,000-message bank SMS test reporting total, valid, filtered, new, duplicate, and elapsed-time figures.
- A simulator with 14 realistic bank-message scenarios, runnable individually or all at once.
- Clear test data after confirmation.

### Sync and notifications
- Sync the SMS inbox after requesting SMS permission, read and process the latest 50 messages.
- Track notifications from messaging apps and InstaPay and send them through the same parsing path.

### Interface and privacy
- Dark and light modes.
- Fully Arabic RTL interface.
- An indicator for online or offline operation.
- Data is stored locally on the device; the documented storage flow does not send SMS messages or balances to a server.

## 2. Technical fixes

### Financial integrity and atomic transactions
- Duplicate detection, transaction insertion, account matching, and balance updates now run inside one SQLite transaction.
- This prevents the database from being left partially updated if a processing step fails.

### Bank-account matching
- Removed the assumption that an account's last four digits are globally unique across all banks.
- Matching checks candidate accounts using both bank identity and the last four digits.
- If there is no clear match or more than one possible match, no account balance is changed.
- Added coverage for bank aliases such as CIB and BM, and avoided destructive replacement behavior that could overwrite an existing account.

### Cash balance vs. available credit
- Separated newAvailableCredit from newBalance.
- The Arabic term “available” in a credit-card message is treated as available credit, not as the account's cash balance.
- Added tests for balance and credit-limit semantics.

### Duplicate protection
- Duplicate keys now use sender identity and event time, rather than message text alone.
- The duplicate-detection window is scoped to sender and time (90 seconds).
- Older records without sender metadata use a conservative exact-message-body fallback.

### SMS reception and import
- Android writes incoming messages to a JSONL file in app-private storage.
- Import uses a take-and-acknowledge flow: messages move to a temporary pending queue and are acknowledged only after the batch is processed.
- If processing stops before acknowledgement, pending messages can be retried.
- Malformed or unreadable rows are skipped so one bad message does not block the entire batch.
- Sender metadata and the original received timestamp are preserved for matching, deduplication, and transaction history.

### Backup and restore
- Restore builds a mapping between old and current account IDs.
- Restored transactions are remapped to the corresponding current accounts.
- SMS source metadata, timestamps, and deduplication keys are preserved.

## 3. Quality checks and verification

- Focused parser and financial-integrity tests passed in the latest documented CI run.
- The full Flutter test suite passed in that documented CI run.
- The Android Release build and APK artifact upload passed in that run.
- Coverage includes duplicate last-four account numbers across different banks, available-credit handling, Arabic/Persian numerals, and identical message bodies from different senders.

> **Verification status:** The emulator check confirming app installation, launch, and the SMS import flow has not yet received final documented sign-off. Passing tests or building an APK does not certify the app for real-world financial use.

## 4. Expected user benefits

- Lower risk of recording the same transaction more than once.
- Lower risk of assigning a transaction to the wrong account when suffixes overlap across banks.
- No balance mutation when account matching is ambiguous.
- Clear separation between cash balance and available credit.
- More resilient import when processing is interrupted or a malformed message is encountered.
- More accurate transaction-to-account links after backup restoration.

## 5. Scope and limitations

This README documents the features, code changes, and checks listed above. It does not prove that every bank is fully supported or that the app is certified for financial use. Before relying on real financial data, complete the emulator verification and review its logs/screenshots, then perform a controlled test on a physical Android device and validate message parsing, balances, and duplicate protection.

## 6. Setup, analysis, tests, and release build

~~~bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
~~~

## Core implementation references

- EgyptSmsParser: bank SMS parsing.
- DatabaseService: SQLite storage, backup/restore, and test utilities.
- NotificationTrackerService: bank notification tracking.
- CategoryRingPainter: spending-category ring chart.
- SmartBankTrackerApp and DashboardScreen: application shell and dashboard.

**Detailed translated reports (kept for reference):** [تقرير الإصلاحات بالعربية](README.ar.md) · [Fixes report in English](README.en.md)
