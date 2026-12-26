// تخزين قايمة الكلمات: كلمات المستخدم في قاعدة البيانات، والجاهزة من الكود.
//
// القاعدة بتحمل **كلمات المستخدم بس**. الكلمات الجاهزة ثابتة في
// `keywords.dart` وبتتقرا مع كلماته وقت القراءة، فملفه ما بيتكتبش فيه صفوف
// هو ما طلبهاش: أول ما يفتح الشاشة بيلاقي الجاهزة، وأول ما يضيف كلمة بتتكتب
// هي لوحدها.
//
// وشيل الكلمة مش بيمسح حاجة من الرسايل. الحركة اللي اتقبلت بكلمة بتفضل صف
// بمبلغه، والصف بيحمل اسم الكلمة اللي قبلته في `transactions.keyword_word`،
// فالشاشة تقدر تقول «الكلمة دي قبلت ١٤ رسالة» وتوريه اللي اتقبل بيها بعد ما
// تشيلها.
import 'package:sqflite/sqflite.dart';

import 'bank_directory.dart';
import 'keywords.dart';
import 'money_storage.dart';

/// جدول كلمات المستخدم.
Future<void> createKeywordsTable(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS keywords (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      word TEXT NOT NULL UNIQUE,
      meaning TEXT NOT NULL,
      account_id INTEGER,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
  ''');
}

/// عمود على المعاملات: الكلمة اللي قررت الصف ده، أو NULL لو اتقرر من غير
/// كلمة (مبلغ من غير كلمة، أو كلمة جاهزة زي «خصم»).
Future<void> addKeywordWordColumn(DatabaseExecutor db) async {
  final List<Map<String, Object?>> columns = await db.rawQuery(
    'PRAGMA table_info(transactions)',
  );
  final bool exists = columns.any(
    (Map<String, Object?> column) =>
        (column['name'] ?? '').toString() == 'keyword_word',
  );
  if (exists) return;
  await db.execute('ALTER TABLE transactions ADD COLUMN keyword_word TEXT');
}

class KeywordsStore {
  KeywordsStore(this.db);

  final DatabaseExecutor db;

  /// القايمة كاملة: كلمات المستخدم الأول (هي الأقوى)، وبعدها الجاهزة.
  ///
  /// الكلمة الجاهزة اللي المستخدم كتبها بنفسه بتتشال من الجاهزة، عشان تظهر
  /// مرة واحدة بمعناه هو.
  Future<List<KeywordEntry>> entries() async {
    final List<Map<String, Object?>> rows = await db.query(
      'keywords',
      orderBy: 'id',
    );
    final Map<int, String> labels = await _accountLabels();
    final List<KeywordEntry> mine = <KeywordEntry>[
      for (final Map<String, Object?> row in rows)
        KeywordEntry.fromRow(
          row,
          accountLabel: labels[row['account_id'] as int?],
        ),
    ];
    final Set<String> mineFolded = mine
        .map((KeywordEntry entry) => foldKeyword(entry.word))
        .toSet();
    return <KeywordEntry>[
      ...mine,
      for (final KeywordEntry seed in seedKeywordEntries())
        if (!mineFolded.contains(foldKeyword(seed.word))) seed,
    ];
  }

  Future<Map<int, String>> _accountLabels() async {
    final List<Map<String, Object?>> rows = await db.query(
      'accounts',
      columns: <String>['id', 'bank_name', 'last4', 'account_type'],
    );
    return <int, String>{
      for (final Map<String, Object?> row in rows)
        row['id'] as int: _label(row),
    };
  }

  String _label(Map<String, Object?> account) {
    final String bank = bankDisplayName(
      (account['bank_name'] ?? '').toString(),
    );
    final String tail = (account['last4'] ?? '').toString();
    return bank.isEmpty ? tail : '$bank • $tail';
  }

  /// بيضيف كلمة للمستخدم، أو بيحدّثها لو موجودة بنفس الكتابة بعد التنضيف.
  ///
  /// بيرجع الخطأ بنص مفهوم بدل ما يرمي: الشاشة بتعرضه للمستخدم.
  Future<KeywordEntry> add({
    required String word,
    required KeywordMeaning meaning,
    int? accountId,
  }) async {
    final String trimmed = word.trim();
    if (trimmed.length < 2) {
      throw ArgumentError('الكلمة قصيرة أوي');
    }
    if (accountId != null) {
      final List<Map<String, Object?>> account = await db.query(
        'accounts',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[accountId],
        limit: 1,
      );
      // الكلمة ما بتنشئش حساب: الحساب اللي مش موجود بيترفض هنا، والحركة
      // بتروح المراجعة بدل ما يتخترع حساب.
      if (account.isEmpty) throw StateError('الحساب مش موجود');
    }
    final List<Map<String, Object?>> all = await db.query('keywords');
    final String folded = foldKeyword(trimmed);
    Map<String, Object?>? existing;
    for (final Map<String, Object?> row in all) {
      if (foldKeyword((row['word'] ?? '').toString()) == folded) {
        existing = row;
        break;
      }
    }
    final String now = DateTime.now().toIso8601String();
    if (existing != null) {
      await db.update(
        'keywords',
        <String, Object?>{
          'word': trimmed,
          'meaning': meaning.name,
          'account_id': accountId,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: <Object?>[existing['id']],
      );
      return KeywordEntry.fromRow(<String, Object?>{
        ...existing,
        'word': trimmed,
        'meaning': meaning.name,
        'account_id': accountId,
      });
    }
    final int id = await db.insert('keywords', <String, Object?>{
      'word': trimmed,
      'meaning': meaning.name,
      'account_id': accountId,
      'created_at': now,
      'updated_at': now,
    });
    return KeywordEntry(
      id: id,
      word: trimmed,
      meaning: meaning,
      accountId: accountId,
    );
  }

  /// عدد الرسايل اللي الكلمة دي قبلتها. بيتقال للمستخدم قبل ما يشيلها.
  Future<int> acceptedCount(String word) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM transactions WHERE keyword_word = ?',
      <Object?>[word],
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  /// بيشيل الكلمة. مفيش أي صف معاملة بيتلمس: الحركات اللي اتقبلت بيها بتفضل
  /// مكانها بمبالغها.
  Future<void> remove(int id) async {
    await db.delete('keywords', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// الرسايل اللي اتقبلت بكلمة اتشالت: صفوف المعاملات اللي `keyword_word`
  /// بتاعها مش موجود في القايمة الحالية. دي اللي بتتعرض في «رسايل اتشالت من
  /// الكلمات»، عشان الرسالة ما تختفيش لما الكلمة تختفي.
  Future<List<Map<String, Object?>>> messagesWithoutTheirWord() async {
    final Set<String> current = (await entries())
        .map((KeywordEntry entry) => foldKeyword(entry.word))
        .toSet();
    // القايمة بتعرض المبلغ جنيه للجنيه (`keywords_page`)، والخزنة بالقرش —
    // فالقراءة بتعدّي على حدود الجنيه زي باقي الشاشات.
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'transactions',
      columns: <String>[
        'id',
        'title',
        'type',
        'amount',
        'raw_sms',
        'received_at',
        'account_id',
        'keyword_word',
      ],
      where: 'keyword_word IS NOT NULL',
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
    return rows
        .where(
          (Map<String, Object?> row) => !current.contains(
            foldKeyword((row['keyword_word'] ?? '').toString()),
          ),
        )
        .toList();
  }
}
