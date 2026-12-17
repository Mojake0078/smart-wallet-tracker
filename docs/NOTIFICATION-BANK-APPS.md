# إشعارات تطبيقات البنوك — الحزم المؤكدة

الميزة «قراءة إشعارات تطبيقات البنوك» بتقرا إشعارات **حزم مكتوبة**. الملف ده
هو التوثيق اللي وراء كل سطر في `lib/notification_sources.dart`: أنهي تطبيق،
لمين، وأنهي بنك.

**العدد: 36 حزمة بتتقرا** — 33 بنك، و2 تطبيق محفظة معزول (WE Pay وأهلي كاش)،
وإنستاباي اللي بيتقرا من غير نسبة لبنك. الباقي (بنوك مالهاش تطبيق مؤكد، وحزم
اتشالت، وحزم هويتها هشّة) كله تحت بالتفصيل.

## إزاي اتأكدنا

كل سطر مقروء من صفحة التطبيق نفسها على Google Play
(`play.google.com/store/apps/details?id=<الحزمة>&hl=en&gl=EG`)، بتاريخ
**17 ديسمبر 2026**: اسم التطبيق من عنوان الصفحة، والمطوّر من السطر اللي تحته،
والحزمة من `id` في الرابط. مفيش حزمة مكتوبة من الذاكرة، ومفيش حزمة اتخمّنت من
اسم بنك.

الرقم في العمود الأول هو رقم البنك في سجل البنك المركزي (`lib/bank_directory.dart`)،
مش ترتيب جديد.

## البنوك (33 من 37)

| # | البنك | التطبيق على المتجر | الحزمة | المطوّر |
| --- | --- | --- | --- | --- |
| 1 | بنك مصر | BM Online | `com.BanqueMisr.MobileBanking` | Banque Misr |
| 2 | البنك الأهلي المصري | NBE Mobile | `com.ofss.obdx.and.nbe.com.eg` | National Bank of Egypt |
| 3 | البنك العقاري المصري العربي | EALB PAL | `com.pcnc.ealb.mobilebanking` | E.A.L.B |
| 4 | البنك الزراعي المصري | Agri-Wallet | `paymob.abe.wallet` | Agricultural Bank of Egypt |
| 5 | بنك التنمية الصناعية | IDB Egypt Mobile Banking | `com.icsfs.mobile.idb` | Industrial Development Bank - IDB |
| 6 | بنك القاهرة | BDC Digital Banking | `com.bdc.eg.mobile` | Banque du Caire |
| 7 | المصرف المتحد | UB Mobile Banking | `eg.intercom.banknet.tub` | The united bank of Egypt |
| 8 | بنك الإسكندرية | ALEXBANK Mobile Banking | `hr.asseco.android.intesa.isbd.mbanking.alex` | ALEXBANK |
| 9 | ميد بنك | MIDBANK Mobile Banking | `com.midbank.internetbanking` | MIDBank S.A.E |
| 10 | البنك التجاري الدولي | CIB Mobile Banking App | `com.cibeg.ddc1.digitalbanking.live` | CIB Egypt |
| 11 | التجاري وفا بنك إيجيبت | Attijari Mobile Egypt | `adria.com.awb.egypt.entreprises` | Attijariwafa bank Egypt |
| 12 | بنك الشركة المصرفية العربية الدولية | saib Mobile Banking | `com.mbanking.saib` | SAIB Bank |
| 13 | كريدي أجريكول مصر | banki Mobile | `com.CA.Push` | Credit Agricole Egypt |
| 14 | بنك الإمارات دبي الوطني | Emirates NBD Egypt | `enbd.mobilebanking.egyptmobile` | Emirates NBD |
| 15 | بنك قناة السويس | SCB Mobile | `com.SCP.Not` | Suez Canal Bank |
| 16 | بنك قطر الوطني | QNB Egypt Mobile Banking | `eg.com.qnb.eazymobile` | QNB |
| 17 | بنك نكست التجاري | Bank NXT Mobile | `com.aiBank.RetailMobile` | Bank NXT |
| 18 | البنك الأهلي الكويتي - مصر | ABK-Egypt | `com.live.abke.direct` | ABK-Egypt |
| 19 | بنك أبوظبي الأول - مصر | FABMISR Mobile | `com.bankaudi.eg` | First Abu Dhabi Bank Misr S.A.E. |
| 20 | بيت التمويل الكويتي - مصر | KFH Egypt Mobile Banking | `com.aub.mobilebanking.phone.eg` | KUWAIT FINANCE HOUSE BANK-EGYPT |
| 21 | بنك فيصل الإسلامي المصري | FIBE ONLINE | `com.fibe.mobile` | Faisal Bank |
| 22 | بنك التعمير والإسكان | HDB Mobile Banking | `com.hdb.mobilebanking` | بنك التعمير والاسكان HD Bank |
| 23 | بنك البركة - مصر | alBaraka Bank Egypt Mobile | `com.albarakaeg.retNew` | Al Baraka Bank Egypt |
| 24 | بنك الكويت الوطني - مصر | NBK Egypt Mobile Banking | `com.nbk.mobilegateway.egy` | National Bank Of Kuwait |
| 25 | مصرف أبوظبي الإسلامي - مصر | ADIB Egypt Mobile Banking | `com.ADIBEgyptPhone` | Abu Dhabi Islamic Bank - Egypt |
| 26 | بنك أبوظبي التجاري - مصر | ADCB-Egypt Mobile | `com.adcb.mobileapp` | ADCB-Egypt |
| 27 | البنك المصري الخليجي | EGBANK Mobile Banking | `com.egbank.mobile.banking` | EGBANK |
| 28 | البنك العربي الإفريقي الدولي | AAIB Mobile | `com.aaib` | Arab African International Bank |
| 29 | بنك إتش إس بي سي مصر | HSBC EG | `com.htsu.hsbcpersonalbanking` | HSBC Technology & Services USA |
| 30 | بنك المؤسسة العربية المصرفية - مصر | ABC Egypt Mobile Banking | `com.bankabc.egyapp` | Bank ABC |
| 31 | البنك المصري لتنمية الصادرات | EBank Mobile Banking | `com.ebe.mobilebanking` | EBank |
| 32 | المصرف العربي الدولي | AIB Mobile App | `eg.com.aib.mobilebanking` | Arab International Bank [EG] |
| 35 | بنك المشرق | Mashreq Egypt | `com.vipera.ts.starter.MashreqEG` | Mashreq |

## المحافظ (3 منسوبة + إنستاباي من غير نسبة)

المحافظ مش بنوك وملهاش رقم على سجل البنك المركزي، فبتاخد أرقام فوق السجل
(101+). اللي بيدخل الخريطة تطبيق **محفظة لوحده**. تطبيق الشركة اللي فيه محفظة
جوه (فودافون، اتصالات، أورنج) مابيدخلش: بيبعت فواتير وعروض وإعلانات كمان،
وأي رقم في إعلان ممكن يتقري كمعاملة. الحزمة اللي مش معزولة مش بتعزل حاجة.

| # | المحفظة | التطبيق على المتجر | الحزمة | المطوّر |
| --- | --- | --- | --- | --- |
| 104 | WE Pay | WE Pay EG | `com.TE.WEWallet` | Telecom Egypt |
| 107 | أهلي كاش (NBE PhoneCash) | NBE-PhoneCash | `com.emeint.android.mwallet` | National Bank of Egypt |

**إنستاباي (`com.egyptianbanks.instapay`، Egyptian Banks Company) بيتقرا بس
مابيتنسبش لبنك.** إنستاباي شبكة مدفوعات بين البنوك: الإشعار بيقول المُرسل
والمستقبل، والحزمة نفسها مابتقولش بنك. نسبة إشعار لبنك من دليل البنوك تخمين،
والتخمين ده ممكن يربط تحويل ببنك غلط. فهو في
`kUnattributedNotificationPackages`: بيتقرا، والمُرسل بيفضل زي ما العنوان
بيقوله، والتحليل هو اللي بيعرف من النص.

## حزم اتشالت بعد مراجعة (3)

دول كانوا في أول نسخة من الخريطة واتشالوا: تطبيق الشركة كله، مش محفظة معزولة.

| # | الحزمة | التطبيق | ليه اتشالت |
| --- | --- | --- | --- |
| 101 | `com.emeint.android.myservices` | Ana Vodafone | تطبيق فودافون كله: فواتير وعروض وإعلانات |
| 102 | `com.etisalat.flous` | etisalat money - EG | تطبيق e& كله |
| 103 | `com.orange.mobinilandme` | Orange Max it - Egypt | تطبيق أورنج كله |

## هوية الحزمة هشّة — تراجع كل إصدار

دول مؤكدين من المتجر زي الباقي، بس هوية الحزمة نفسها ممكن تتغير من غير ما حد
ياخد باله. أي واحد فيهم بيتأكد من صفحته على المتجر مع كل إصدار:

- **29 HSBC** — `com.htsu.hsbcpersonalbanking`، والمطوّر «HSBC Technology & Services USA» مش HSBC مصر، والحزمة نفسها مش مكتوب فيها مصر.
- **35 المشرق** — `com.vipera.ts.starter.MashreqEG` قالب مورّد (Vipera)، مش حزمة بتبان كإنها للبنك، وعنوان التطبيق على المتجر فيه عربي.
- **107 أهلي كاش** — `com.emeint.android.mwallet`، نطاق `com.emeint` بتاع فودافون مش البنك؛ التطبيق نفسه بيقول NBE-PhoneCash.
- **28 AAIB** — `com.aaib` قصيرة ومش مقروء منها البنك.
- **13 كريدي أجريكول** — `com.CA.Push` قصيرة ومش مقروء منها البنك (التطبيق اسمه banki Mobile).
- **15 قناة السويس** — `com.SCP.Not` قصيرة ومش مقروء منها البنك.

## بنوك مفيش لها تطبيق مؤكد (4) ومحفظة واحدة

دول **مش** في الخريطة، لأن الحزمة اللي مالقيناش ليها توثيق مش هتتكتب بالتخمين.
لو نزل تطبيق لواحد منهم، السطر بيتزود في `lib/notification_sources.dart` بس.

| # | البنك | اللي لاقيناه | ليه ماتكتبش |
| --- | --- | --- | --- |
| 33 | سيتي بنك - مصر | `com.citi.mobile.cdbe` — CitiDirect، مطوّره Citibank N.A. | تطبيق خدمات الشركات، مش تطبيق حسابات الأفراد في مصر |
| 34 | البنك العربي | `com.arabbank.arabimobilev2` — Arabi-Mobile، مطوّره Arab Bank Plc. | صفحته بتتكلم عن الأردن وفروعه، ومفيش فيها ذكر لمصر؛ مش مؤكد إنه بيخدم حسابات مصر |
| 36 | ستاندرد تشارترد | تطبيقات ستاندرد تشارترد لبلاد تانية (البحرين، بنجلاديش، فيتنام، سنغافورة...) | مفيش تطبيق مصر في النتائج |
| 37 | ون بنك | `com.cibl.obl` — ONE Bank App (ONE Bank Limited) و`com.one.onecustomer` — ONE Cash | الأول بنك بنجلاديشي والتاني محفظة يمنية؛ الاتنين مش البنك المصري |
| 106 | ميزة | `com.meeza.meezamerchant` — Meeza Merchant | تطبيق التجار، مش تطبيق حامل الكارت |

## حزم اترفضت بعد ما اتفتحت

دول مالهمش علاقة بالبنك اللي البحث طلّعهم عشانه — سايبهم هنا عشان اللي
بيراجع القايمة يشوف إن كل سطر اتفتح واتقري، مش اتاخد من أول نتيجة:

- `com.nextbank.ec.mobile.agribank` — «Agricultural Bank» بتاع **الفلبين**، طلع في بحث البنك الزراعي المصري.
- `com.orangewallet` — «Orange Wallet» لمطوّر اسمه Orange Crypto، مش أورنج مصر.
- `com.orange.orangemoney_customer` — Orange Money **الأردن**.
- `com.meeza.meeza_user_app` — «Meeza Food Dash»، تطبيق أكل مش محفظة.
- `io.paysky.orange` — «اورنچ كاش Merchant»، تطبيق التجار.

## اللي لسه محتاج جهاز

القايمة دي بتقول **مين** التطبيق و**لمين**. إن كل تطبيق فيهم بيعمل إشعار
معاملة فعلاً — النص اللي المحلل بيقراه — ده بيتأكد على موبايل فيه التطبيق
مثبّت ومفعّل له الإشعارات، مش من المتجر. اللي بيتأكد من غير جهاز هو إن
الإشعار لو وصل من الحزمة دي هيتقري، ومُرسله هيتحسب على البنك الصح.
