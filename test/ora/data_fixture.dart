/// بيانات ثابتة لاختبارات مسار البيانات: شهر واحد بحركات معروفة، ومعه الحالات
/// اللي الشاشات لازم تتعامل معاها (حركة بره الفترة، حركة من غير حساب، حركة
/// من غير تاريخ، حركة محاكاة).
///
/// الأرقام هنا متحسوبة بالإيد عشان الاختبار يقارن بيها، ومش متولّدة من نفس
/// الكود اللي بيتحقق منه.
library;

/// الساعة الثابتة لكل الاختبارات واللقطات: 17 ديسمبر 2026، 3 العصر.
DateTime oraTestNow() => DateTime(2026, 12, 17, 15, 0);

Map<String, dynamic> _account({
  required int id,
  required String bank,
  required String type,
  required String last4,
  required double balance,
  double? creditLimit,
}) =>
    <String, dynamic>{
      'id': id,
      'bank_name': bank,
      'account_type': type,
      'last4': last4,
      'balance': balance,
      'closed_at': null,
      'wallet_number': null,
      'credit_limit': creditLimit,
      'statement_day': null,
      'due_day': null,
      'legacy_available': 0,
    };

Map<String, dynamic> _tx({
  required int id,
  required int? accountId,
  required String type,
  required double amount,
  required String category,
  required String title,
  String? receivedAt,
  String? createdAt,
  String? sender = 'CIB',
  String? reference,
  String? dedupeKey,
}) =>
    <String, dynamic>{
      'id': id,
      'account_id': accountId,
      'title': title,
      'type': type,
      'amount': amount,
      'category': category,
      'raw_sms': 'رسالة تجريبية $id',
      'source_sender': sender,
      'received_at': receivedAt,
      'created_at': createdAt ?? receivedAt,
      'dedupe_key': dedupeKey ?? 'test|$id',
      'manual_account_choice': 0,
      'sync_balance_excluded': 0,
      'category_rule': null,
      'account_tail': null,
      'counterparty': null,
      'reference': reference,
      'keyword_word': null,
    };

List<Map<String, dynamic>> oraFixtureAccounts() => <Map<String, dynamic>>[
      _account(
        id: 1,
        bank: 'CIB',
        type: 'bank_current',
        last4: '6520',
        balance: 9700,
      ),
      _account(
        id: 2,
        bank: 'Emirates NBD',
        type: 'credit_card',
        last4: '4512',
        balance: 2400,
        creditLimit: 20000,
      ),
    ];

/// حركات ديسمبر 2026 + وحدة بره الفترة + وحدة من غير تاريخ.
List<Map<String, dynamic>> oraFixtureTransactions() => <Map<String, dynamic>>[
      _tx(
        id: 1,
        accountId: 1,
        type: 'debit',
        amount: 300.00,
        category: 'food',
        title: 'سوبر ماركت',
        receivedAt: '2026-12-02T10:15:00.000',
      ),
      _tx(
        id: 2,
        accountId: 1,
        type: 'debit',
        amount: 120.50,
        category: 'restaurants',
        title: 'مطعم',
        receivedAt: '2026-12-03T20:40:00.000',
      ),
      _tx(
        id: 3,
        accountId: 1,
        type: 'credit',
        amount: 5000.00,
        category: 'income',
        title: 'راتب',
        receivedAt: '2026-12-05T09:00:00.000',
      ),
      _tx(
        id: 4,
        accountId: 2,
        type: 'debit',
        amount: 75.25,
        category: 'transport',
        title: 'أوبر',
        receivedAt: '2026-12-07T18:30:00.000',
      ),
      _tx(
        id: 5,
        accountId: 1,
        type: 'credit',
        amount: 120.00,
        category: 'other',
        title: 'استرداد كاش باك',
        receivedAt: '2026-12-10T12:00:00.000',
      ),
      _tx(
        id: 6,
        accountId: 1,
        type: 'transfer',
        amount: 1000.00,
        category: 'transfers',
        title: 'تحويل بين حساباتي',
        receivedAt: '2026-12-12T11:00:00.000',
      ),
      _tx(
        id: 7,
        accountId: null,
        type: 'debit',
        amount: 60.00,
        category: 'other',
        title: 'حاجة صغيرة',
        receivedAt: '2026-12-14T16:20:00.000',
        sender: null,
      ),
      _tx(
        id: 8,
        accountId: 1,
        type: 'debit',
        amount: 10.00,
        category: 'other',
        title: 'حركة محاكاة',
        receivedAt: '2026-12-15T08:00:00.000',
        dedupeKey: 'simulator|8',
      ),
      // بره الفترة المختارة: نوفمبر.
      _tx(
        id: 9,
        accountId: 1,
        type: 'debit',
        amount: 999.00,
        category: 'food',
        title: 'مشتريات نوفمبر',
        receivedAt: '2026-11-20T13:00:00.000',
      ),
      // من غير تاريخ خالص: مش بتتحسب في أي فترة، والاختبار بيتأكد إنها بتتقال.
      _tx(
        id: 10,
        accountId: 1,
        type: 'debit',
        amount: 45.00,
        category: 'other',
        title: 'من غير تاريخ',
        receivedAt: null,
        createdAt: null,
      ),
    ];
