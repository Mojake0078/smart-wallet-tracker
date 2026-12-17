/// Bundled sample SMS, synthetic and for the test menu only.
/// Never feed this catalog into the regular SMS inbox/import. A newly found
/// format goes here with a unique ID and a test, using invented values only.
/// See docs/sms-simulator-cases.md for the maintenance checklist and inventory.
const simulatorSmsCases = <Map<String, String>>[
  {
    'id': 'atm-debit',
    'label': '1. خصم ATM (البنك الأهلي NBE)',
    'sender': 'NBE',
    'sms':
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
  },
  {
    'id': 'salary-credit',
    'label': '2. إضافة راتب (البنك الأهلي NBE)',
    'sender': 'NBE',
    'sms':
        'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.',
  },
  {
    'id': 'credit-card-purchase',
    'label': '3. شراء بطاقة ائتمان (CIB - كارفور)',
    'sender': 'CIB',
    'sms':
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
  },
  {
    'id': 'online-debit-card-purchase',
    'label': '4. شراء أونلاين بطاقة خصم (QNB - أمازون)',
    'sender': 'QNB',
    'sms':
        'تم خصم مبلغ 450.00 جم من بطاقة الخصم المباشر ***3321 مقابل عملية شراء عبر الإنترنت لدى AMAZON.EG بتاريخ 10/12/2026. رصيدك المتاح 11,360.00 جم.',
  },
  {
    'id': 'prepaid-card-top-up',
    'label': '5. تغذية بطاقة مسبقة الدفع (بنك مصر)',
    'sender': 'BM',
    'sms':
        'تم إيداع مبلغ 3,000.00 جنيه مصري في بطاقتك المنتهية بـ 7740 بتاريخ 10/12/2026 الساعة 11:05. الرصيد المتاح بالبطاقة الآن هو 3,120.00 جنيه مصري.',
  },
  {
    'id': 'card-refund',
    'label': '6. استرداد أموال Refund (CIB - نون)',
    'sender': 'CIB',
    'sms':
        'Refund Alert: EGP 450.00 from NOON.COM has been credited back to your card ending with 6520 on 10/12/2026. Available balance is EGP 49,209.50.',
  },
  {
    'id': 'declined-card-purchase',
    'label': '7. عملية مرفوضة (يتم تجاهلها تلقائياً)',
    'sender': 'CIB',
    'sms':
        'Declined: Transaction of EGP 5,000.00 on card ***6520 at IKEA EGYPT on 10/12/2026 was declined due to insufficient funds.',
  },
  {
    'id': 'instapay-out-standalone',
    'label': '8. تحويل صادر إنستاباي (InstaPay)',
    'sender': 'InstaPay',
    'sms':
        'تم تنفيذ معاملة تحويل لحظي بمبلغ 2,500.00 جم إلى ahmed.ali@instapay بنجاح. رقم المرجع 610948271.',
  },
  {
    'id': 'instapay-in-standalone',
    'label': '9. تحويل وارد إنستاباي (InstaPay)',
    'sender': 'InstaPay',
    'sms':
        'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 10/12/2026. Ref: 610948990.',
  },
  {
    'id': 'wallet-outgoing-with-fee',
    'label': '10. تحويل فودافون كاش (VF-Cash)',
    'sender': 'VF-Cash',
    'sms':
        'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 1,499 جنيه.',
  },
  {
    'id': 'wallet-incoming',
    'label': '11. استلام فودافون كاش (VF-Cash)',
    'sender': 'VF-Cash',
    'sms':
        'تم استلام مبلغ 1,200 جنيه من رقم 01098765432. رصيدك الحالي في فودافون كاش هو 2,699 جنيه.',
  },
  {
    'id': 'electricity-bill',
    'label': '12. سداد فاتورة كهرباء (بنك مصر)',
    'sender': 'BM',
    'sms':
        'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.',
  },
  {
    'id': 'food-delivery-purchase',
    'label': '13. طلب طعام (طلبات - Talabat)',
    'sender': 'QNB',
    'sms':
        'Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 10/12/2026 21:05. Avl Bal: EGP 11,010.00.',
  },
  {
    'id': 'otp',
    'label': '14. رسالة تحقق OTP (يتم تجاهلها بأمان)',
    'sender': 'NBE',
    'sms':
        'رمز التحقق الخاص بك هو 849201 لإتمام عملية بمبلغ 5,000.00 جم. لا تشارك الرمز مع أحد.',
  },
  {
    'id': 'ipn-bank-outgoing-masked',
    'label': '15. تحويل صادر عبر إنستاباي من مرسل البنك، برقم حساب مقنّع',
    'sender': 'CIB',
    'sms':
        'Transfer of EGP 255.50 has been instantly debited from your account '
        'XXX675 through IPN on 16-12-2026 11:20 with Ref. simipn15.',
  },
  {
    'id': 'ipn-bank-incoming',
    'label': '16. تحويل وارد عبر إنستاباي من مرسل البنك',
    'sender': 'NBE',
    'sms':
        'Transfer of EGP 325.75 has been instantly credited to your account '
        '***6062 through IPN on 16-12-2026 11:50 with Ref. simipn16.',
  },
  {
    'id': 'direct-debit-ar',
    'label': '17. خصم من الحساب من غير اسم تاجر',
    'sender': 'BM',
    'sms':
        'تم خصم مبلغ 25.50 جم من حسابك رقم ***8063 بتاريخ 16/12/2026 '
        'الساعة 12:40. رصيدك المتاح 974.50 جم.',
  },
  {
    'id': 'timeline-salary',
    'label': '18. التايم لاين (١ من ٢): إضافة راتب',
    'sender': 'NBE',
    'sms':
        'تم إضافة مبلغ 12,250.00 جم إلى حسابك رقم ***6062 بتاريخ '
        '17/12/2026 الساعة 09:15 (تحويل راتب).',
  },
  {
    'id': 'timeline-uber',
    'label': '19. التايم لاين (٢ من ٢): مشوار أوبر بعد الراتب',
    'sender': 'NBE',
    'sms':
        'تم خصم مبلغ 84.25 جم من حسابك رقم ***6062 لدى UBER '
        'بتاريخ 17/12/2026 الساعة 09:41.',
  },
  {
    'id': 'instapay-debit-masked-tail',
    'label': '20. خصم إنستاباي من مرسل البنك بذيل مقنّع (البنك التجاري الدولي)',
    'sender': 'CIB',
    'sms':
        'Transfer of EGP 1,240.50 has been instantly debited from your account '
        'XXX520 through IPN on 04-12-2026 16:04 with Ref. simipn20.',
  },
  {
    'id': 'credit-card-full-tail',
    'label': '21. نفس الكارت مكتوب بالأربع أرقام كاملة (البنك التجاري الدولي)',
    'sender': 'CIB',
    'sms':
        'Your Credit Card ending with 6520 was used for EGP 3,399.00 at '
        'CARREFOUR EGYPT on 10-DEC-2026 18:20. '
        'Available credit limit is EGP 43,601.00.',
  },
  {
    'id': 'own-account-transfer',
    'label': '22. تحويل بين حساباتك (البنك الأهلي)',
    'sender': 'NBE',
    'sms':
        'تم تحويل مبلغ 700.00 جم من حسابك رقم ***4512 إلى حسابك الآخر '
        'بتاريخ 10/12/2026.',
  },
  {
    'id': 'bank-transfer-to-number',
    'label': '23. تحويل من الحساب لرقم مستفيد (بنك مصر)',
    'sender': 'BM',
    'sms':
        'تم تحويل مبلغ 3,000.00 جم من حسابك ***3091 إلى رقم 01123456789 '
        'بتاريخ 10/12/2026. رصيدك المتاح 10,560.00 جم.',
  },
  {
    'id': 'bank-fee',
    'label': '24. رسوم خدمة على الحساب (بنك مصر)',
    'sender': 'BM',
    'sms':
        'تم خصم رسوم خدمة بمبلغ 25.00 جم من حسابك ***3091 بتاريخ 10/12/2026. '
        'رصيدك المتاح 13,535.00 جم.',
  },
  {
    'id': 'card-instalment',
    'label': '25. قسط على بطاقة ائتمان (البنك التجاري الدولي)',
    'sender': 'CIB',
    'sms':
        'تم خصم قسط بمبلغ 1,875.00 جم من بطاقتكم الائتمانية المنتهية بـ 6520 '
        'لدى B.TECH بتاريخ 10/12/2026 (القسط 3 من 12). '
        'رصيدكم المتاح 41,726.00 جم.',
  },
  {
    'id': 'unreadable-account-transfer',
    'label': '26. تحويل برقم مقنّع نصّه، لا يُربط بحساب (البنك الأهلي)',
    'sender': 'NBE',
    'sms':
        'Your Transfer of EGP 9,750.00 has been deducted from your account '
        '44XXX22XXX31. If you did not initiate this request',
  },
];
