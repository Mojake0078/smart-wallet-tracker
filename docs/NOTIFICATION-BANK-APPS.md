# إشعارات تطبيقات البنوك — الحزم المؤكدة

الميزة «قراءة إشعارات تطبيقات البنوك» بتقرا إشعارات **حزم مكتوبة**. الملف ده
هو التوثيق اللي وراء كل سطر في `lib/notification_sources.dart`: أنهي تطبيق،
لمين، وأنهي بنك.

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

## المحافظ (6)

المحافظ مش بنوك وملهاش رقم على سجل البنك المركزي، فبتاخد أرقام فوق السجل
(101+). محفظة فودافون كاش وأورنج كاش **جوه تطبيق الشركة**، مش تطبيق لوحدها:
سطر المحفظة في الخريطة هو تطبيق الشركة، وده اللي إشعار المحفظة بيطلع منه.

| # | المحفظة | التطبيق على المتجر | الحزمة | المطوّر |
| --- | --- | --- | --- | --- |
| 101 | فودافون كاش | Ana Vodafone | `com.emeint.android.myservices` | Vodafone Egypt |
| 102 | اتصالات كاش | etisalat money - EG | `com.etisalat.flous` | e& Egypt |
| 103 | أورنج كاش | Orange Max it - Egypt | `com.orange.mobinilandme` | Orange Egypt |
| 104 | WE Pay | WE Pay EG | `com.TE.WEWallet` | Telecom Egypt |
| 105 | إنستاباي | InstaPay Egypt | `com.egyptianbanks.instapay` | Egyptian Banks Company |
| 107 | أهلي كاش (NBE PhoneCash) | NBE-PhoneCash | `com.emeint.android.mwallet` | National Bank of Egypt |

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
