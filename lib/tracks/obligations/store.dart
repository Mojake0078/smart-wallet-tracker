// تخزين شغل المسار: جداولنا لوحدنا، من غير أي تعديل في جداول التطبيق.
//
// كل جدول هنا `CREATE TABLE IF NOT EXISTS` وبيتعمل عند أول استخدام، فمفيش
// ترقية قاعدة ولا لمس لصفوف قديمة. الجداول المشتركة (الحسابات، الاشتراكات،
// الأقساط، الحركات) بنقراها بس — مفيش كتابة فيها من المسار ده، عشان ما يبقاش
// فيه مصدرين للحقيقة على نفس الرقم.
import '../../money_storage.dart';

import 'package:sqflite/sqflite.dart';

import '../../instalments.dart';
import '../../main.dart' show DatabaseService;
import 'card_due.dart';
import 'gameya.dart';
import 'loans.dart';
import 'paid_marks.dart';
import 'split_bill.dart';

/// اللي شاشة «علّم مدفوع» بتقراه من التطبيق.
class ObligationSources {
  const ObligationSources({
    required this.plans,
    required this.subscriptions,
    required this.transactions,
  });

  final List<InstalmentPlan> plans;
  final List<Map<String, dynamic>> subscriptions;
  final List<Map<String, dynamic>> transactions;
}

/// اللي الشاشات بتكلّمه. الاختبارات بتحط نسخة مزيفة أو قاعدة في الذاكرة.
abstract class ObligationsRepository {
  Future<List<PaidMark>> loadMarks();

  /// بترجّع `alreadyPaid` لو العلامة موجودة قبل كده (ومابتضيفش حاجة).
  Future<MarkPaidOutcome> saveMark(PaidMark mark);

  /// بترجّع العلامة (زر «تراجع» بعد لمسة غلط).
  Future<void> deleteMark(PaidMark mark);

  Future<ObligationSources> loadObligationSources();

  /// كروت الائتمان المفتوحة، وكل واحد بشروطه.
  Future<List<CardTerms>> loadCards();

  Future<void> saveCardTerms({
    required int accountId,
    int? dueDay,
    int? statementDay,
    double? minimumDue,
    required int reminderDaysBefore,
    required bool reminderEnabled,
  });

  Future<List<Gameya>> loadGameyas();

  Future<Gameya> saveGameya(Gameya gameya);

  Future<void> stopGameya(int id, DateTime at);

  Future<List<Loan>> loadLoans();

  Future<Loan> saveLoan(Loan loan);

  Future<LoanEvent> addLoanEvent({
    required int loanId,
    required LoanEventKind kind,
    required double amount,
    String? note,
    required DateTime at,
  });

  Future<List<BillSplit>> loadSplits();

  Future<BillSplit> saveSplit(BillSplit split);

  Future<void> setSplitSharePaid({
    required int splitId,
    required String person,
    required bool paid,
    required DateTime at,
  });

  Future<void> markSplitShared({
    required int splitId,
    required String recipient,
    required DateTime at,
  });
}

/// التنفيذ على قاعدة التطبيق.
class SqliteObligationsRepository implements ObligationsRepository {
  SqliteObligationsRepository({Future<Database> Function()? open})
    : _open = open ?? (() => DatabaseService.instance.database);

  final Future<Database> Function() _open;
  bool _schemaReady = false;

  Future<Database> _db() async {
    final Database db = await _open();
    if (!_schemaReady) {
      await createBackupSchema(db);
      _schemaReady = true;
    }
    return db;
  }

  static Future<void> createBackupSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_obligation_marks (
        kind TEXT NOT NULL,
        source_id INTEGER NOT NULL,
        period_key TEXT NOT NULL,
        amount INTEGER NOT NULL CHECK (amount IS NULL OR typeof(amount) = 'integer'),
        paid_at TEXT NOT NULL,
        PRIMARY KEY (kind, source_id, period_key)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_card_terms (
        account_id INTEGER PRIMARY KEY,
        due_day INTEGER,
        statement_day INTEGER,
        minimum_due INTEGER CHECK (minimum_due IS NULL OR typeof(minimum_due) = 'integer'),
        reminder_days_before INTEGER NOT NULL DEFAULT 2,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_gameyas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        share_amount INTEGER NOT NULL CHECK (share_amount IS NULL OR typeof(share_amount) = 'integer'),
        monthly_day INTEGER NOT NULL,
        start_month TEXT NOT NULL,
        admin_name TEXT NOT NULL,
        stopped_at TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_gameya_members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        gameya_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        shares INTEGER NOT NULL DEFAULT 1,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_loans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person TEXT NOT NULL,
        principal INTEGER NOT NULL CHECK (principal IS NULL OR typeof(principal) = 'integer'),
        my_share INTEGER NOT NULL CHECK (my_share IS NULL OR typeof(my_share) = 'integer'),
        note TEXT,
        opened_at TEXT NOT NULL,
        closed_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_loan_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        loan_id INTEGER NOT NULL,
        kind TEXT NOT NULL,
        amount INTEGER NOT NULL CHECK (amount IS NULL OR typeof(amount) = 'integer'),
        at TEXT NOT NULL,
        note TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_splits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        total INTEGER NOT NULL CHECK (total IS NULL OR typeof(total) = 'integer'),
        payer TEXT NOT NULL,
        reference TEXT NOT NULL,
        created_at TEXT NOT NULL,
        shared_at TEXT,
        shared_with TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ora_split_shares (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        split_id INTEGER NOT NULL,
        person TEXT NOT NULL,
        amount INTEGER NOT NULL CHECK (amount IS NULL OR typeof(amount) = 'integer'),
        paid INTEGER NOT NULL DEFAULT 0,
        paid_at TEXT
      )
    ''');
  }

  @override
  Future<List<PaidMark>> loadMarks() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'ora_obligation_marks',
      orderBy: 'paid_at DESC',
    );
    return <PaidMark>[
      for (final Map<String, Object?> row in rows)
        if (PaidMark.fromRow(row) != null) PaidMark.fromRow(row)!,
    ];
  }

  @override
  Future<MarkPaidOutcome> saveMark(PaidMark mark) async {
    final Database db = await _db();
    final int id = await db.insertPounds(
      'ora_obligation_marks',
      mark.toRow(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return id == 0 ? MarkPaidOutcome.alreadyPaid : MarkPaidOutcome.recorded;
  }

  @override
  Future<void> deleteMark(PaidMark mark) async {
    final Database db = await _db();
    await db.delete(
      'ora_obligation_marks',
      where: 'kind = ? AND source_id = ? AND period_key = ?',
      whereArgs: <Object?>[mark.kind.id, mark.sourceId, mark.periodKey],
    );
  }

  @override
  Future<ObligationSources> loadObligationSources() async {
    final Database db = await _db();
    final List<Map<String, Object?>> planRows = await db.queryPounds(
      'instalment_plans',
      orderBy: 'id',
    );
    final List<Map<String, Object?>> subscriptionRows = await db.queryPounds(
      'subscriptions',
      orderBy: 'next_due_at',
    );
    final List<Map<String, Object?>> transactionRows = await db.queryPounds(
      'transactions',
      columns: <String>['type', 'amount', 'received_at', 'created_at'],
      orderBy: 'id DESC',
      limit: 400,
    );
    return ObligationSources(
      plans: <InstalmentPlan>[
        for (final Map<String, Object?> row in planRows)
          InstalmentPlan(
            id: (row['id'] as num?)?.toInt() ?? 0,
            providerName: '${row['provider_name'] ?? ''}',
            providerMark: '${row['provider_mark'] ?? ''}',
            monthlyAmount: (row['monthly_amount'] as num?)?.toDouble() ?? 0,
            instalmentCount: (row['instalment_count'] as num?)?.toInt() ?? 0,
            paidCount: (row['paid_count'] as num?)?.toInt() ?? 0,
            startDate:
                DateTime.tryParse('${row['start_date'] ?? ''}') ??
                DateTime.now(),
            status: '${row['status']}' == 'finished'
                ? PlanStatus.finished
                : PlanStatus.active,
            purchasePrice: (row['purchase_price'] as num?)?.toDouble(),
            downPayment: (row['down_payment'] as num?)?.toDouble(),
            financedAmount: (row['financed_amount'] as num?)?.toDouble(),
            ratePercent: (row['rate_percent'] as num?)?.toDouble(),
            categoryId: row['category_id']?.toString(),
            reminderEnabled: (row['reminder_enabled'] as num?)?.toInt() != 0,
            reminderDaysBefore:
                (row['reminder_days_before'] as num?)?.toInt() ?? 2,
            colorIndex: (row['color_index'] as num?)?.toInt() ?? 0,
          ),
      ],
      subscriptions: <Map<String, dynamic>>[
        for (final Map<String, Object?> row in subscriptionRows)
          Map<String, dynamic>.from(row),
      ],
      transactions: <Map<String, dynamic>>[
        for (final Map<String, Object?> row in transactionRows)
          Map<String, dynamic>.from(row),
      ],
    );
  }

  @override
  Future<List<CardTerms>> loadCards() async {
    final Database db = await _db();
    final List<Map<String, Object?>> accounts = await db.queryPounds(
      'accounts',
      where: "account_type = 'credit_card' AND closed_at IS NULL",
      orderBy: 'id',
    );
    final List<Map<String, Object?>> terms = await db.queryPounds(
      'ora_card_terms',
    );
    final Map<int, Map<String, Object?>> byAccount =
        <int, Map<String, Object?>>{
          for (final Map<String, Object?> row in terms)
            if (row['account_id'] is num)
              (row['account_id'] as num).toInt(): row,
        };
    return <CardTerms>[
      for (final Map<String, Object?> account in accounts)
        CardTerms.fromRows(
          account,
          terms: byAccount[(account['id'] as num?)?.toInt() ?? 0],
        ),
    ];
  }

  @override
  Future<void> saveCardTerms({
    required int accountId,
    int? dueDay,
    int? statementDay,
    double? minimumDue,
    required int reminderDaysBefore,
    required bool reminderEnabled,
  }) async {
    final Database db = await _db();
    await db.insertPounds('ora_card_terms', <String, Object?>{
      'account_id': accountId,
      'due_day': dueDay,
      'statement_day': statementDay,
      'minimum_due': minimumDue,
      'reminder_days_before': reminderDaysBefore,
      'reminder_enabled': reminderEnabled ? 1 : 0,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<Gameya>> loadGameyas() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'ora_gameyas',
      orderBy: 'id DESC',
    );
    final List<Map<String, Object?>> memberRows = await db.query(
      'ora_gameya_members',
      orderBy: 'position, id',
    );
    return <Gameya>[
      for (final Map<String, Object?> row in rows)
        Gameya(
          id: (row['id'] as num?)?.toInt() ?? 0,
          name: '${row['name'] ?? ''}',
          shareAmount: (row['share_amount'] as num?)?.toDouble() ?? 0,
          monthlyDay: (row['monthly_day'] as num?)?.toInt() ?? 1,
          startMonth:
              DateTime.tryParse('${row['start_month'] ?? ''}') ??
              DateTime.now(),
          adminName: '${row['admin_name'] ?? ''}',
          stoppedAt: DateTime.tryParse('${row['stopped_at'] ?? ''}'),
          createdAt: DateTime.tryParse('${row['created_at'] ?? ''}'),
          members: <GameyaMember>[
            for (final Map<String, Object?> member in memberRows)
              if ((member['gameya_id'] as num?)?.toInt() ==
                  (row['id'] as num?)?.toInt())
                GameyaMember(
                  name: '${member['name'] ?? ''}',
                  shares: (member['shares'] as num?)?.toInt() ?? 1,
                ),
          ],
        ),
    ];
  }

  @override
  Future<Gameya> saveGameya(Gameya gameya) async {
    final Database db = await _db();
    final Map<String, Object?> row = <String, Object?>{
      'name': gameya.name,
      'share_amount': gameya.shareAmount,
      'monthly_day': gameya.monthlyDay,
      'start_month': DateTime(
        gameya.startMonth.year,
        gameya.startMonth.month,
      ).toIso8601String(),
      'admin_name': gameya.adminName,
      'stopped_at': gameya.stoppedAt?.toIso8601String(),
      'created_at': (gameya.createdAt ?? DateTime.now()).toIso8601String(),
    };
    int id = gameya.id;
    if (id == 0) {
      id = await db.insertPounds('ora_gameyas', row);
    } else {
      await db.updatePounds(
        'ora_gameyas',
        row,
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      await db.delete(
        'ora_gameya_members',
        where: 'gameya_id = ?',
        whereArgs: <Object?>[id],
      );
    }
    for (int i = 0; i < gameya.members.length; i++) {
      await db.insert('ora_gameya_members', <String, Object?>{
        'gameya_id': id,
        'name': gameya.members[i].name.trim(),
        'shares': gameya.members[i].shares,
        'position': i,
      });
    }
    return Gameya(
      id: id,
      name: gameya.name,
      shareAmount: gameya.shareAmount,
      monthlyDay: gameya.monthlyDay,
      startMonth: gameya.startMonth,
      members: gameya.members,
      adminName: gameya.adminName,
      stoppedAt: gameya.stoppedAt,
      createdAt: gameya.createdAt ?? DateTime.now(),
    );
  }

  @override
  Future<void> stopGameya(int id, DateTime at) async {
    final Database db = await _db();
    await db.updatePounds(
      'ora_gameyas',
      <String, Object?>{'stopped_at': at.toIso8601String()},
      where: 'id = ? AND stopped_at IS NULL',
      whereArgs: <Object?>[id],
    );
  }

  @override
  Future<List<Loan>> loadLoans() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'ora_loans',
      orderBy: 'id DESC',
    );
    final List<Map<String, Object?>> eventRows = await db.queryPounds(
      'ora_loan_events',
      orderBy: 'at, id',
    );
    return <Loan>[
      for (final Map<String, Object?> row in rows)
        Loan(
          id: (row['id'] as num?)?.toInt() ?? 0,
          person: '${row['person'] ?? ''}',
          principal: (row['principal'] as num?)?.toDouble() ?? 0,
          myShare: (row['my_share'] as num?)?.toDouble() ?? 0,
          openedAt:
              DateTime.tryParse('${row['opened_at'] ?? ''}') ?? DateTime.now(),
          note: row['note']?.toString(),
          closedAt: DateTime.tryParse('${row['closed_at'] ?? ''}'),
          events: <LoanEvent>[
            for (final Map<String, Object?> event in eventRows)
              if ((event['loan_id'] as num?)?.toInt() ==
                  (row['id'] as num?)?.toInt())
                if (LoanEventKindText.fromId(event['kind']?.toString()) != null)
                  LoanEvent(
                    id: (event['id'] as num?)?.toInt() ?? 0,
                    loanId: (event['loan_id'] as num?)?.toInt() ?? 0,
                    kind: LoanEventKindText.fromId(event['kind']?.toString())!,
                    amount: (event['amount'] as num?)?.toDouble() ?? 0,
                    at:
                        DateTime.tryParse('${event['at'] ?? ''}') ??
                        DateTime.now(),
                    note: event['note']?.toString(),
                  ),
          ],
        ),
    ];
  }

  @override
  Future<Loan> saveLoan(Loan loan) async {
    final Database db = await _db();
    final int id = await db.insertPounds('ora_loans', <String, Object?>{
      'person': loan.person.trim(),
      'principal': loan.principal,
      'my_share': loan.myShare,
      'note': loan.note,
      'opened_at': loan.openedAt.toIso8601String(),
      'closed_at': loan.closedAt?.toIso8601String(),
    });
    return Loan(
      id: id,
      person: loan.person.trim(),
      principal: loan.principal,
      myShare: loan.myShare,
      openedAt: loan.openedAt,
      note: loan.note,
      closedAt: loan.closedAt,
    );
  }

  @override
  Future<LoanEvent> addLoanEvent({
    required int loanId,
    required LoanEventKind kind,
    required double amount,
    String? note,
    required DateTime at,
  }) async {
    final Database db = await _db();
    final int id = await db.insertPounds('ora_loan_events', <String, Object?>{
      'loan_id': loanId,
      'kind': kind.id,
      'amount': amount,
      'at': at.toIso8601String(),
      'note': note,
    });
    return LoanEvent(
      id: id,
      loanId: loanId,
      kind: kind,
      amount: amount,
      at: at,
      note: note,
    );
  }

  @override
  Future<List<BillSplit>> loadSplits() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'ora_splits',
      orderBy: 'id DESC',
    );
    final List<Map<String, Object?>> shareRows = await db.queryPounds(
      'ora_split_shares',
      orderBy: 'id',
    );
    return <BillSplit>[
      for (final Map<String, Object?> row in rows)
        BillSplit(
          id: (row['id'] as num?)?.toInt() ?? 0,
          title: '${row['title'] ?? ''}',
          total: (row['total'] as num?)?.toDouble() ?? 0,
          payer: '${row['payer'] ?? ''}',
          reference: '${row['reference'] ?? ''}',
          createdAt:
              DateTime.tryParse('${row['created_at'] ?? ''}') ?? DateTime.now(),
          sharedAt: DateTime.tryParse('${row['shared_at'] ?? ''}'),
          sharedWith: row['shared_with']?.toString(),
          shares: <SplitShare>[
            for (final Map<String, Object?> share in shareRows)
              if ((share['split_id'] as num?)?.toInt() ==
                  (row['id'] as num?)?.toInt())
                SplitShare(
                  person: '${share['person'] ?? ''}',
                  amount: (share['amount'] as num?)?.toDouble() ?? 0,
                  paid: (share['paid'] as num?)?.toInt() == 1,
                  paidAt: DateTime.tryParse('${share['paid_at'] ?? ''}'),
                ),
          ],
        ),
    ];
  }

  @override
  Future<BillSplit> saveSplit(BillSplit split) async {
    final Database db = await _db();
    final int id = await db.insertPounds('ora_splits', <String, Object?>{
      'title': split.title.trim(),
      'total': split.total,
      'payer': split.payer.trim(),
      'reference': split.reference,
      'created_at': split.createdAt.toIso8601String(),
      'shared_at': split.sharedAt?.toIso8601String(),
      'shared_with': split.sharedWith,
    });
    for (final SplitShare share in split.shares) {
      await db.insertPounds('ora_split_shares', <String, Object?>{
        'split_id': id,
        'person': share.person.trim(),
        'amount': share.amount,
        'paid': share.paid ? 1 : 0,
        'paid_at': share.paidAt?.toIso8601String(),
      });
    }
    return BillSplit(
      id: id,
      title: split.title,
      total: split.total,
      payer: split.payer,
      reference: split.reference,
      createdAt: split.createdAt,
      shares: split.shares,
      sharedAt: split.sharedAt,
      sharedWith: split.sharedWith,
    );
  }

  @override
  Future<void> setSplitSharePaid({
    required int splitId,
    required String person,
    required bool paid,
    required DateTime at,
  }) async {
    final Database db = await _db();
    await db.updatePounds(
      'ora_split_shares',
      <String, Object?>{
        'paid': paid ? 1 : 0,
        'paid_at': paid ? at.toIso8601String() : null,
      },
      where: 'split_id = ? AND person = ?',
      whereArgs: <Object?>[splitId, person.trim()],
    );
  }

  @override
  Future<void> markSplitShared({
    required int splitId,
    required String recipient,
    required DateTime at,
  }) async {
    final Database db = await _db();
    await db.updatePounds(
      'ora_splits',
      <String, Object?>{
        'shared_at': at.toIso8601String(),
        'shared_with': recipient.trim(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[splitId],
    );
  }
}
