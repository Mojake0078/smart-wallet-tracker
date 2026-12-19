// كشف حساب لحساب واحد: شهر بشهر، بنفس بطاقة المعاملة اللي في باقي التطبيق.
//
// الملف ده هو الناقص اللي بند 121 بيشاور عليه: `TransactionCard` وصفّ القائمة
// كانوا موجودين، ومكانش فيه شاشة كشف حساب في `lib`.
//
// القواعد اللي بيمشي عليها:
// - المبلغ كله من `formatMoney`، فالإشارة والفواصل والعملة زي أي مكان تاني.
// - مفيش نداء شبكة: الكشف بيقرا من نفس القاعدة المحلية.
// - الحالات الخمسة موجودة كأثر: تحميل، فراغ، خطأ مع «حاول تاني»، والبيانات.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'bank_card_theme.dart';
import 'main.dart' show DatabaseService;
import 'money_format.dart';
import 'transaction_card.dart';

/// حركات شهر واحد ومجموعها.
@immutable
class StatementSlice {
  const StatementSlice({required this.rows, required this.total});

  final List<Map<String, dynamic>> rows;

  /// عدد الحركات في الشهر — ممكن يكون أكبر من [rows] لو الشهر طويل.
  final int total;
}

/// بيعمل تحميل الكشف. الاختبارات بتحط واحد مزيّف، فالشاشة بتتجرّب من غير قاعدة.
typedef StatementLoader = Future<StatementSlice> Function(
    int accountId, DateTime month);

Future<StatementSlice> loadStatementFromDatabase(
    int accountId, DateTime month, {DatabaseService? db}) async {
  final DatabaseService service = db ?? DatabaseService.instance;
  // جوّه طابور الكتابة: الصفوف والعدد قراءتين، ووسط استيراد دفعة العدد بيطلع
  // أكبر من الصفوف اللي في الإيد — «٥ من ٢٠٥» اللي مابيطابقش بعضه.
  return service.serializedWrite(() async {
    final List<Map<String, dynamic>> rows = await service.transactionsPage(
      accountId: accountId,
      month: month,
      limit: 200,
      offset: 0,
    );
    final int total =
        await service.transactionsCount(accountId: accountId, month: month);
    return StatementSlice(rows: rows, total: total);
  });
}

const List<String> kStatementMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

class StatementPage extends StatefulWidget {
  const StatementPage({
    super.key,
    required this.accountId,
    required this.accountName,
    this.bankName = '',
    this.loader,
    this.today,
  });

  final int accountId;
  final String accountName;

  /// اسم البنك اللي بيحدد شكل بطاقة المعاملة.
  final String bankName;

  final StatementLoader? loader;

  /// للاختبار: الشهر اللي الشاشة بتفتح عليه.
  final DateTime? today;

  @override
  State<StatementPage> createState() => _StatementPageState();
}

class _StatementPageState extends State<StatementPage> {
  late DateTime _month;
  late Future<StatementSlice> _future;

  @override
  void initState() {
    super.initState();
    final DateTime now = widget.today ?? DateTime.now();
    _month = DateTime(now.year, now.month);
    _future = _load();
  }

  Future<StatementSlice> _load() {
    final StatementLoader loader = widget.loader ?? loadStatementFromDatabase;
    return loader(widget.accountId, _month);
  }

  void _go(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
      _future = _load();
    });
  }

  void _retry() => setState(() { _future = _load(); });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('كشف الحساب · ${widget.accountName}'),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _MonthBar(
              month: _month,
              onPrev: () => _go(-1),
              onNext: () => _go(1),
            ),
            Expanded(
              child: FutureBuilder<StatementSlice>(
                future: _future,
                builder: (BuildContext context,
                    AsyncSnapshot<StatementSlice> snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      key: Key('statement-loading'),
                      child: CircularProgressIndicator(),
                    );
                  }
                  if (snapshot.hasError) {
                    return _StatementMessage(
                      key: const Key('statement-error'),
                      icon: Icons.error_outline,
                      title: 'مقدرناش نقرا الكشف',
                      body: 'البيانات محفوظة على الجهاز، والمحاولة تاني مش هتضيّع حاجة.',
                      actionLabel: 'حاول تاني',
                      onAction: _retry,
                    );
                  }
                  final StatementSlice? slice = snapshot.data;
                  if (slice == null || slice.rows.isEmpty) {
                    return _StatementMessage(
                      key: const Key('statement-empty'),
                      icon: Icons.receipt_long_outlined,
                      title: 'مفيش حركات في الشهر ده',
                      body: 'جرّب شهر تاني، أو استقبل رسالة من البنك وهتلاقيها هنا.',
                    );
                  }
                  return _StatementBody(
                    rows: slice.rows,
                    total: slice.total,
                    bankName: widget.bankName,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: <Widget>[
          IconButton(
            key: const Key('statement-prev'),
            tooltip: 'الشهر اللي فات',
            icon: Icon(Icons.chevron_right, color: muted),
            onPressed: onPrev,
          ),
          Expanded(
            child: Text(
              '${kStatementMonths[month.month - 1]} ${month.year}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          IconButton(
            key: const Key('statement-next'),
            tooltip: 'الشهر اللي جاي',
            icon: Icon(Icons.chevron_left, color: muted),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _StatementBody extends StatelessWidget {
  const _StatementBody({
    required this.rows,
    required this.total,
    required this.bankName,
  });

  final List<Map<String, dynamic>> rows;
  final int total;
  final String bankName;

  static String _typeOf(Map<String, dynamic> row) =>
      (row['type'] ?? 'debit').toString();

  @override
  Widget build(BuildContext context) {
    double moneyIn = 0;
    double moneyOut = 0;
    for (final Map<String, dynamic> row in rows) {
      final double amount = (row['amount'] as num? ?? 0).toDouble();
      if (_typeOf(row) == 'credit') {
        moneyIn += amount;
      } else {
        moneyOut += amount;
      }
    }
    final double net = moneyIn - moneyOut;
    final BankCardTheme theme =
        cardThemeFor(bankThemeIdFor(bankName));
    final double cardWidth = MediaQuery.sizeOf(context).width - 32;
    String two(int v) => v.toString().padLeft(2, '0');

    return ListView(
      key: const Key('statement-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _Total(
                key: const Key('statement-total-in'),
                label: 'داخل',
                value: formatMoney(moneyIn),
                color: AppColors.credit(context),
              ),
            ),
            Expanded(
              child: _Total(
                key: const Key('statement-total-out'),
                label: 'مصروف',
                value: formatMoney(moneyOut),
                color: AppColors.debit(context),
              ),
            ),
            Expanded(
              child: _Total(
                key: const Key('statement-total-net'),
                label: 'الصافي',
                value: formatMoney(net, showPlus: net > 0),
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (total > rows.length)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'بيتعرض $rows.length من $total حركة في الشهر ده',
              style: TextStyle(
                  fontSize: 11, color: AppColors.secondaryText(context)),
            ),
          ),
        for (final Map<String, dynamic> row in rows) ...<Widget>[
          TransactionCard(
            data: _cardData(row, theme, two),
            width: cardWidth,
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  TransactionCardData _cardData(
      Map<String, dynamic> row, BankCardTheme theme, String Function(int) two) {
    final DateTime? when = DateTime.tryParse(
        (row['received_at'] ?? row['created_at'] ?? '').toString());
    final String type = _typeOf(row);
    return TransactionCardData(
      bankTheme: theme,
      amount: (row['amount'] as num? ?? 0).toDouble(),
      direction: type == 'credit'
          ? TxDirection.income
          : (type == 'transfer' ? TxDirection.transfer : TxDirection.expense),
      merchant: row['title']?.toString(),
      dateText:
          when == null ? null : '${two(when.day)}/${two(when.month)}/${when.year}',
      timeText: when == null ? null : '${two(when.hour)}:${two(when.minute)}',
      rawText: (row['raw_sms'] ?? '').toString(),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
              fontSize: 11, color: AppColors.secondaryText(context)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}

class _StatementMessage extends StatelessWidget {
  const _StatementMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 36, color: muted),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(body,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, height: 1.5, color: muted)),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('statement-retry'),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
