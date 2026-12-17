// شاشة «كل العمليات»: القايمة الكاملة، وبحث واحد بيدوّر في المتجر والفئة
// والمبلغ، وفلاتر النوع والمدة والفواتير، وتجميع بالتاريخ، وإجمالي اللي
// الفلتر بيطابقه.
//
// القاعدة هي اللي بتفلتر وتبحث وتجمع، مش الشاشة: القايمة بتتقرا صفحة ورا
// صفحة، فأي تصفية فوق المحمّل بس بتبقى كذبة أول ما المستخدم ينزل صفحة
// تانية. والإجمالي بيتقرا باستعلام لوحده، عشان مايتغيّرش لما الصفحة تكبر.
//
// المبالغ كلها بتعدّي من `formatMoney` في money_format.dart، والفلوس في
// القاعدة REAL دلوقتي — مفيش أي افتراض قروش صحيحة هنا.
import 'dart:async';

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'bank_directory.dart';
import 'bank_logo.dart';
import 'categories.dart';
import 'fee_link.dart';
import 'money_format.dart';
import 'operation_label.dart';

/// صفحة القايمة. نفس حجم الصفحة اللي الرئيسية بتستخدمه.
const int kTransactionsPageSize = 50;

/// اختيار «الحساب» في الشيت. معرّفات الحسابات أرقام موجبة، فالصفر والسالب
/// ما بيتعارضوش مع أي حساب حقيقي.
const int kAccountAll = 0;
const int kAccountUnlinked = -1;

const List<String> _weekdaysAr = <String>[
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> _monthsAr = <String>[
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

/// فلتر الشاشة كامل في قيمة واحدة. الشاشة بتبعته للقاعدة زي ما هو، فمفيش
/// تصفية تانية خفية فوق الصفوف.
@immutable
class TransactionsFilter {
  const TransactionsFilter({
    this.query = '',
    this.type = 'all',
    this.month,
    this.billsOnly = false,
    this.unlinkedOnly = false,
    this.accountId,
    this.sort = 'newest',
  });

  /// نص البحث: متجر، فئة، أو مبلغ.
  final String query;

  /// all | debit | credit | transfer
  final String type;

  final DateTime? month;
  final bool billsOnly;
  final bool unlinkedOnly;

  /// حساب بعينه، أو null مع `unlinkedOnly = false` يعني «كل الحسابات».
  /// الشرط في القاعدة واحد للحالتين: `unlinkedOnly` بياخد الأولوية على
  /// `accountId`، زي ما هو في `_txSearchWhere` في main.dart.
  final int? accountId;

  /// newest | oldest | amount
  final String sort;

  bool get isFiltering =>
      query.trim().isNotEmpty ||
      type != 'all' ||
      month != null ||
      billsOnly ||
      unlinkedOnly ||
      accountId != null;
}

/// الشاشة بتاخد دوال القراءة من برّه بدل ما تستورد قاعدة البيانات: كده
/// الاختبار بيشغّل نفس الشاشة على قاعدة مؤقتة، والكود ما بيعرفش حاجة عن
/// مكان التخزين.
class TransactionsPage extends StatefulWidget {
  const TransactionsPage({
    super.key,
    required this.load,
    required this.count,
    required this.totals,
    required this.months,
    required this.accounts,
    required this.onOpen,
  });

  final Future<List<Map<String, dynamic>>> Function(
      TransactionsFilter filter, int limit, int offset) load;
  final Future<int> Function(TransactionsFilter filter) count;
  final Future<Map<String, double>> Function(TransactionsFilter filter) totals;
  final Future<List<DateTime>> Function() months;
  final List<Map<String, dynamic>> accounts;
  final void Function(Map<String, dynamic> transaction) onOpen;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  TransactionsFilter _filter = const TransactionsFilter();

  List<Map<String, dynamic>> _rows = <Map<String, dynamic>>[];
  int _total = 0;
  Map<String, double> _sums = <String, double>{};
  List<DateTime> _months = <DateTime>[];

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;

  /// كل قراءة بتاخد رقم، واللي بيرجع متأخر بيتشال. من غير كده كتابة حرفين
  /// ورا بعض بتخلي نتيجة البحث الأول ترسم فوق التانية.
  int _requestId = 0;

  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
    unawaited(_loadMonths());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadMonths() async {
    try {
      final List<DateTime> months = await widget.months();
      if (!mounted) return;
      setState(() => _months = months);
    } catch (error) {
      debugPrint('TX_MONTHS_FAILED >>> $error');
    }
  }

  Future<void> _reload() async {
    final int id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<Object?> loaded = await Future.wait<Object?>(<Future<Object?>>[
        widget.load(_filter, kTransactionsPageSize, 0),
        widget.count(_filter),
        widget.totals(_filter),
      ]);
      if (!mounted || id != _requestId) return;
      final List<Map<String, dynamic>> rows =
          loaded[0]! as List<Map<String, dynamic>>;
      final int total = loaded[1]! as int;
      setState(() {
        _rows = rows;
        _total = total;
        _sums = loaded[2]! as Map<String, double>;
        _hasMore = rows.length < total;
        _loading = false;
      });
    } catch (error) {
      debugPrint('TX_SEARCH_FAILED >>> $error');
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = 'ما قدرناش نقرا المعاملات. جرّب تاني.';
      });
    }
  }

  /// الصفحة اللي بعدها. اللي متحمّل بالفعل هو الـoffset، والعدد الكلي هو اللي
  /// بيقول فيه صفحات تانية ولا لأ.
  Future<void> _loadOlder() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    final int id = _requestId;
    try {
      final List<Map<String, dynamic>> rows = await widget.load(
          _filter, kTransactionsPageSize, _rows.length);
      if (!mounted || id != _requestId) return;
      setState(() {
        _rows = <Map<String, dynamic>>[..._rows, ...rows];
        _hasMore = _rows.length < _total;
      });
    } catch (error) {
      debugPrint('TX_SEARCH_MORE_FAILED >>> $error');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _applyFilter(TransactionsFilter next) {
    setState(() => _filter = next);
    unawaited(_reload());
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      _applyFilter(TransactionsFilter(
        query: value,
        type: _filter.type,
        month: _filter.month,
        billsOnly: _filter.billsOnly,
        accountId: _filter.accountId,
        unlinkedOnly: _filter.unlinkedOnly,
        sort: _filter.sort,
      ));
    });
  }

  String _monthLabel(DateTime month) => _monthsAr[month.month - 1];

  String _accountLabel(int? id) {
    if (id == null) return 'من غير حساب';
    for (final Map<String, dynamic> account in widget.accounts) {
      if (account['id'] == id) {
        final String bank =
            bankDisplayName('${account['bank_name'] ?? ''}');
        final String last4 = '${account['last4'] ?? ''}';
        return last4.isEmpty ? bank : '$bank • $last4';
      }
    }
    return 'حساب مش موجود';
  }

  /// اسم الحساب المختار في الفلتر، أو null لما يكون «كل الحسابات».
  String? get _accountChoiceLabel {
    if (_filter.unlinkedOnly) return 'من غير حساب';
    final int? id = _filter.accountId;
    return id == null ? null : _accountLabel(id);
  }

  Widget? _choiceMark(BuildContext ctx, bool selected) => selected
      ? Icon(AppIcons.checkCircle, color: Theme.of(ctx).colorScheme.primary)
      : null;

  /// اختيار «الحساب»: كل الحسابات، «من غير حساب»، أو حساب بعينه.
  ///
  /// نفس مجموعة «الحساب» اللي في تصفية الرئيسية وبنفس المعنى: «من غير حساب»
  /// بيقصّ على المعاملات اللي مالها حساب، والحساب بيعرض معاملاته هو بس.
  /// الاختيار بيتحفظ في `_filter` زي باقي الفلاتر، فبيفضل بعد ما الشيت يتقفل؛
  /// والإلغاء (null) ما بيغيّرش حاجة.
  Future<void> _pickAccount() async {
    final int current = _filter.unlinkedOnly
        ? kAccountUnlinked
        : (_filter.accountId ?? kAccountAll);
    final int? picked = await showModalBottomSheet<int>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            // المجموعة ما بتختفيش لما مفيش حسابات: العنوان بيفضل، والسطر
            // بيقول الحقيقة. مفيش زرار «أضف حساب» هنا عن قصد — الشاشة
            // بتاخد قايمة الحسابات وقت ما تتفتح، فحساب بيتضاف من هنا
            // مش هيظهر في الشيب غير بعد الرجوع للرئيسية؛ السطر الصادق
            // أحسن من زرار يوعد بحاجة الشاشة مش هتشوفها.
            if (widget.accounts.isEmpty) ...<Widget>[
              const Padding(
                padding: EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
                child: Text('الحساب',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
                child: Text('مفيش حسابات مضافة لسه',
                    key: const Key('tx-account-empty'),
                    style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
              ),
            ] else ...<Widget>[
              ListTile(
                key: const Key('tx-account-all'),
                title: const Text('كل الحسابات'),
                trailing: _choiceMark(ctx, current == kAccountAll),
                onTap: () => Navigator.of(ctx).pop(kAccountAll),
              ),
              ListTile(
                key: const Key('tx-account-unlinked'),
                title: const Text('من غير حساب'),
                trailing: _choiceMark(ctx, current == kAccountUnlinked),
                onTap: () => Navigator.of(ctx).pop(kAccountUnlinked),
              ),
              for (final Map<String, dynamic> account in widget.accounts)
                ListTile(
                  key: Key('tx-account-${account['id']}'),
                  title: Text(_accountLabel(account['id'] as int)),
                  trailing: _choiceMark(ctx, current == account['id']),
                  onTap: () => Navigator.of(ctx).pop(account['id'] as int),
                ),
            ],
          ],
        ),
      ),
    );
    if (picked == null) return;
    _applyFilter(TransactionsFilter(
      query: _filter.query,
      type: _filter.type,
      month: _filter.month,
      billsOnly: _filter.billsOnly,
      accountId: picked > 0 ? picked : null,
      unlinkedOnly: picked == kAccountUnlinked,
      sort: _filter.sort,
    ));
  }

  static DateTime? _at(Map<String, dynamic> row) => DateTime.tryParse(
        '${row['received_at'] ?? row['created_at'] ?? ''}',
      )?.toLocal();

  String _dayLabel(DateTime day) =>
      '${_weekdaysAr[day.weekday - 1]} ${day.day} ${_monthsAr[day.month - 1]}';

  /// تجميع بالتاريخ على اللي متحمّل. الصفوف جاية مرتبة من القاعدة، فالتجميع
  /// بيحافظ على الترتيب؛ ولما صفحة تانية تتضاف، نفس اليوم بيتجمّع تاني في
  /// مجموعته بدل ما يتكرر.
  List<MapEntry<String, List<Map<String, dynamic>>>> _grouped() {
    final List<MapEntry<String, List<Map<String, dynamic>>>> groups =
        <MapEntry<String, List<Map<String, dynamic>>>>[];
    for (final Map<String, dynamic> row in _rows) {
      final DateTime? at = _at(row);
      final String key = at == null
          ? 'unknown'
          : '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';
      if (groups.isNotEmpty && groups.last.key == key) {
        groups.last.value.add(row);
      } else {
        groups.add(MapEntry<String, List<Map<String, dynamic>>>(
            key, <Map<String, dynamic>>[row]));
      }
    }
    return groups;
  }

  Future<void> _pickMonth() async {
    final DateTime now = DateTime.now();
    final Set<String> seen = <String>{};
    final List<DateTime> months = <DateTime>[];
    for (final DateTime d in <DateTime>[
      DateTime(now.year, now.month),
      ..._months,
    ]) {
      if (d.year > 1970 && seen.add('${d.year}-${d.month}')) months.add(d);
    }
    months.sort((DateTime a, DateTime b) => b.compareTo(a));
    final DateTime? picked = await showModalBottomSheet<DateTime?>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            ListTile(
              key: const Key('tx-month-all'),
              title: const Text('كل الشهور'),
              trailing: _filter.month == null
                  ? Icon(AppIcons.checkCircle,
                      color: Theme.of(ctx).colorScheme.primary)
                  : null,
              onTap: () => Navigator.of(ctx).pop(null),
            ),
            for (final DateTime month in months)
              ListTile(
                title: Text('${_monthsAr[month.month - 1]} ${month.year}'),
                trailing: _filter.month?.year == month.year &&
                        _filter.month?.month == month.month
                    ? Icon(AppIcons.checkCircle,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () => Navigator.of(ctx).pop(month),
              ),
          ],
        ),
      ),
    );
    // الإلغاء (null) و«كل الشهور» (null) نفس القيمة؛ الفرق إن الإلغاء
    // مابيغيّرش حاجة. عشان كده «كل الشهور» بيتمسح بالزرار بتاعه في الفلتر.
    if (picked == null) {
      if (_filter.month != null) {
        _applyFilter(TransactionsFilter(
          query: _filter.query,
          type: _filter.type,
          billsOnly: _filter.billsOnly,
          accountId: _filter.accountId,
          unlinkedOnly: _filter.unlinkedOnly,
          sort: _filter.sort,
        ));
      }
      return;
    }
    _applyFilter(TransactionsFilter(
      query: _filter.query,
      type: _filter.type,
      month: picked,
      billsOnly: _filter.billsOnly,
      accountId: _filter.accountId,
      unlinkedOnly: _filter.unlinkedOnly,
      sort: _filter.sort,
    ));
  }

  String get _totalLabel => switch (_filter.type) {
        'credit' => 'إجمالي الدخل',
        'transfer' => 'إجمالي التحويلات',
        _ => 'إجمالي المصروفات',
      };

  double get _totalValue => switch (_filter.type) {
        'credit' => _sums['credit'] ?? 0,
        'transfer' => _sums['transfer'] ?? 0,
        _ => _sums['debit'] ?? 0,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('كل العمليات'),
        actions: <Widget>[
          if (_filter.isFiltering)
            IconButton(
              key: const Key('tx-reset-all'),
              tooltip: 'امسح البحث والفلاتر',
              icon: const Icon(AppIcons.x, size: 20),
              onPressed: () {
                _search.clear();
                _applyFilter(const TransactionsFilter());
              },
            ),
          PopupMenuButton<String>(
            key: const Key('tx-sort-menu'),
            tooltip: 'الترتيب',
            icon: const Icon(AppIcons.arrowsDownUp, size: 20),
            initialValue: _filter.sort,
            onSelected: (String value) => _applyFilter(TransactionsFilter(
              query: _filter.query,
              type: _filter.type,
              month: _filter.month,
              billsOnly: _filter.billsOnly,
              accountId: _filter.accountId,
              unlinkedOnly: _filter.unlinkedOnly,
              sort: value,
            )),
            itemBuilder: (BuildContext ctx) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'newest', child: Text('الأحدث أولاً')),
              PopupMenuItem<String>(value: 'oldest', child: Text('الأقدم أولاً')),
              PopupMenuItem<String>(value: 'amount', child: Text('الأكبر مبلغاً')),
            ],
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _searchField(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _segments(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: _chips(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: _totalLine(),
          ),
          const Divider(height: 1),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _searchField() {
    return TextField(
      key: const Key('tx-search-field'),
      controller: _search,
      textInputAction: TextInputAction.search,
      onChanged: _onQueryChanged,
      decoration: InputDecoration(
        hintText: 'ابحث عن متجر، فئة، أو مبلغ',
        prefixIcon: const Icon(AppIcons.magnifyingGlass, size: 20),
        suffixIcon: _filter.query.trim().isEmpty
            ? null
            : IconButton(
                key: const Key('tx-search-clear'),
                icon: const Icon(AppIcons.x, size: 16),
                onPressed: () {
                  _search.clear();
                  _applyFilter(TransactionsFilter(
                    type: _filter.type,
                    month: _filter.month,
                    billsOnly: _filter.billsOnly,
                    accountId: _filter.accountId,
                    unlinkedOnly: _filter.unlinkedOnly,
                    sort: _filter.sort,
                  ));
                },
              ),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _segments() {
    return SegmentedButton<String>(
      key: const Key('tx-type-segments'),
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      // مفيش TextStyle مكتوب بالإيد هنا: أي نمط محلي من غير عيلة الخط بيقطع
      // وراثة خط التطبيق، والحروف العربية بتطلع مربعات.
      //
      // المختار بياخد أخضر التطبيق اللي بيعدّي التباين في الوضعين
      // (AppColors.credit)، مش لون السكيم الافتراضي اللي بيطلع نص غامق على
      // غامق في الوضع الليلي.
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        backgroundColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? Theme.of(context).colorScheme.primary.withOpacity(0.16)
              : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? AppColors.credit(context)
              : AppColors.secondaryText(context),
        ),
      ),
      segments: const <ButtonSegment<String>>[
        ButtonSegment<String>(value: 'all', label: Text('الكل')),
        ButtonSegment<String>(value: 'debit', label: Text('مصروفات')),
        ButtonSegment<String>(value: 'credit', label: Text('دخل')),
        ButtonSegment<String>(value: 'transfer', label: Text('تحويلات')),
      ],
      selected: <String>{_filter.type},
      onSelectionChanged: (Set<String> selection) => _applyFilter(
        TransactionsFilter(
          query: _filter.query,
          type: selection.first,
          month: _filter.month,
          billsOnly: _filter.billsOnly,
          accountId: _filter.accountId,
          unlinkedOnly: _filter.unlinkedOnly,
          sort: _filter.sort,
        ),
      ),
    );
  }

  Widget _chips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          FilterChip(
            key: const Key('tx-chip-period'),
            showCheckmark: false,
            avatar: const Icon(AppIcons.calendarDots, size: 16),
            label: Text(_filter.month == null
                ? 'المدة'
                : _monthLabel(_filter.month!)),
            selected: _filter.month != null,
            onSelected: (_) => unawaited(_pickMonth()),
          ),
          const SizedBox(width: 8),
          FilterChip(
            key: const Key('tx-chip-bills'),
            showCheckmark: false,
            avatar: const Icon(AppIcons.receipt, size: 16),
            label: const Text('فواتير'),
            selected: _filter.billsOnly,
            onSelected: (bool on) => _applyFilter(TransactionsFilter(
              query: _filter.query,
              type: _filter.type,
              month: _filter.month,
              billsOnly: on,
              accountId: _filter.accountId,
              unlinkedOnly: _filter.unlinkedOnly,
              sort: _filter.sort,
            )),
          ),
          const SizedBox(width: 8),
          FilterChip(
            key: const Key('tx-chip-transfers'),
            showCheckmark: false,
            avatar: const Icon(AppIcons.arrowsLeftRight, size: 16),
            label: const Text('تحويلات'),
            selected: _filter.type == 'transfer',
            onSelected: (bool on) => _applyFilter(TransactionsFilter(
              query: _filter.query,
              type: on ? 'transfer' : 'all',
              month: _filter.month,
              billsOnly: _filter.billsOnly,
              accountId: _filter.accountId,
              unlinkedOnly: _filter.unlinkedOnly,
              sort: _filter.sort,
            )),
          ),
          ...<Widget>[
            const SizedBox(width: 8),
            // مجموعة «الحساب» زي ما هي في تصفية الرئيسية: «من غير حساب»
            // بيسيب اللي مالوش حساب بس، والحساب بيقصّ على معاملاته هو.
            FilterChip(
              key: const Key('tx-chip-account'),
              showCheckmark: false,
              avatar: const Icon(AppIcons.wallet, size: 16),
              label: Text(_accountChoiceLabel ?? 'الحساب'),
              selected:
                  _filter.accountId != null || _filter.unlinkedOnly,
              onSelected: (_) => unawaited(_pickAccount()),
            ),
          ],
        ],
      ),
    );
  }

  /// الإجمالي هو إجمالي اللي الفلتر بيطابقه في القاعدة كلها، مش اللي
  /// متحمّل في الصفحة. العدد جنبه بيقول الصفحة فيها كام من كام.
  Widget _totalLine() {
    final Color secondary = AppColors.secondaryText(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(_totalLabel,
                  key: const Key('tx-total-label'),
                  style: TextStyle(fontSize: 12, color: secondary)),
              const SizedBox(height: 2),
              Text('$_total معاملة',
                  key: const Key('tx-total-count'),
                  style: TextStyle(fontSize: 11, color: secondary)),
            ],
          ),
        ),
        MoneyText(
          formatMoney(_totalValue),
          key: const Key('tx-total-value'),
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
          child: Padding(
        padding: EdgeInsets.all(24),
        child: CircularProgressIndicator(),
      ));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.tonal(
                key: const Key('tx-retry'),
                onPressed: () => unawaited(_reload()),
                child: const Text('جرّب تاني'),
              ),
            ],
          ),
        ),
      );
    }
    if (_rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _filter.isFiltering
                ? 'مفيش معاملات تطابق البحث أو الفلتر ده.'
                : 'لا توجد معاملات مسجّلة بعد. ستظهر هنا معاملاتك بعد استيراد رسائل البنك.',
            key: const Key('tx-empty'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryText(context)),
          ),
        ),
      );
    }

    final List<MapEntry<String, List<Map<String, dynamic>>>> groups =
        _grouped();
    // رسوم التحويل: الصف اللي اتربط بتحويل بيتعرض جوه بطاقة التحويل،
    // ومابيفضلش صف لوحده تحتيه. الربط على دليل (fee_link.dart)، واللي مش
    // متأكدين منه بيفضل صف عادي.
    final Map<int, int> feeLinks = linkTransferFees(_rows);
    final Map<int, Map<String, dynamic>> feeForTransfer =
        <int, Map<String, dynamic>>{};
    for (final MapEntry<int, int> link in feeLinks.entries) {
      for (final Map<String, dynamic> row in _rows) {
        if (row['id'] == link.key) {
          feeForTransfer[link.value] = row;
          break;
        }
      }
    }
    final Set<int> linkedFees = feeLinks.keys.toSet();
    final List<Object> items = <Object>[];
    for (final MapEntry<String, List<Map<String, dynamic>>> group in groups) {
      items.add(group.key);
      items.addAll(group.value
          .where((Map<String, dynamic> row) => !linkedFees.contains(row['id'])));
    }

    return ListView.builder(
      key: const Key('tx-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: items.length + (_hasMore ? 1 : 0),
      itemBuilder: (BuildContext ctx, int index) {
        if (index == items.length) return _loadOlderButton();
        final Object item = items[index];
        if (item is String) {
          return _dayHeader(item, groups);
        }
        final Map<String, dynamic> row = item as Map<String, dynamic>;
        final Map<String, dynamic>? fee = feeForTransfer[row['id']];
        return fee == null
            ? _transactionTile(row)
            : _transactionTileWithFee(row, fee);
      },
    );
  }

  Widget _dayHeader(
      String key, List<MapEntry<String, List<Map<String, dynamic>>>> groups) {
    final DateTime? day = DateTime.tryParse(key);
    final String label = day == null ? 'تاريخ غير معروف' : _dayLabel(day);
    final double? dayTotal = day == null
        ? null
        : groups
            .firstWhere((MapEntry<String, List<Map<String, dynamic>>> g) =>
                g.key == key)
            .value
            .fold<double>(
              0,
              (double sum, Map<String, dynamic> row) =>
                  sum +
                  (row['type'] == 'debit'
                      ? (row['amount'] as num).toDouble()
                      : 0),
            );
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Row(
        children: <Widget>[
          Container(
            width: 4,
            height: 14,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              key: Key('tx-day-$key'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
          if (dayTotal != null && dayTotal > 0)
            MoneyText(
              '-${formatMoney(dayTotal, withCurrency: false)}',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.debit(context),
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _transactionTile(Map<String, dynamic> row) {
    final bool isCredit = row['type'] == 'credit';
    final bool isTransfer = row['type'] == 'transfer';
    final AppCategory cat = categoryFor(row['category']?.toString());
    final Color amountColor = isTransfer
        ? AppColors.secondaryText(context)
        : (isCredit ? AppColors.credit(context) : AppColors.debit(context));
    final String title = (row['title'] ?? '').toString();
    final String subtitle =
        isOperationTitle(title) ? _accountLabel(row['account_id'] as int?) : '${cat.label} • ${_accountLabel(row['account_id'] as int?)}';

    return GestureDetector(
      onTap: () => widget.onOpen(row),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cat.color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(cat.icon, color: cat.color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.secondaryText(context), fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            MoneyText(
              '${isTransfer ? '' : (isCredit ? '+' : '-')}'
              '${formatMoney(row['amount'] as num, withCurrency: false)}',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: amountColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// تحويل إنستاباي ورسومه في بطاقة واحدة: الصفين بيتقروا حركة واحدة،
  /// والخط بينهم هو اللي بيقول إن الرسوم تابعة للتحويل ده بالتحديد.
  ///
  /// المبالغ زي ما هي: -X للتحويل و-Y للرسوم، ومجموعهم هو اللي الإجمالي
  /// فوق بيعدّه مرة واحدة لكل صف — مفيش صف بيتشال من الحساب هنا.
  Widget _transactionTileWithFee(
      Map<String, dynamic> transfer, Map<String, dynamic> fee) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: <Widget>[
          _pairRow(
            transfer,
            key: Key('tx-pair-transfer-${transfer['id']}'),
            title: 'إنستاباي',
            // عنوان الصف هو اسم الخدمة، فالسطر اللي تحته بيقول الطرف التاني
            // (إيميل أو رقم) والحساب — من غير ما يكرر «إنستاباي» تاني.
            subtitle: <String>[
              if ('${transfer['title'] ?? ''}'.trim().isNotEmpty &&
                  '${transfer['title']}'.trim() != 'إنستاباي')
                '${transfer['title']}',
              _accountLabel(transfer['account_id'] as int?),
            ].join(' • '),
            instapay: true,
          ),
          // الخط الرأسي بين الصفين، تحت خانة العلامة بالظبط.
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 2,
                  height: 12,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ],
            ),
          ),
          _pairRow(
            fee,
            key: Key('tx-pair-fee-${fee['id']}'),
            title: 'رسوم التحويل',
            subtitle:
                '${categoryFor(fee['category']?.toString()).label} • ${_accountLabel(fee['account_id'] as int?)}',
            instapay: false,
          ),
        ],
      ),
    );
  }

  /// صف واحد جوه البطاقة: علامة أو أيقونة، الاسم، سطر تحتيه، والمبلغ.
  Widget _pairRow(
    Map<String, dynamic> row, {
    required Key key,
    required String title,
    required String subtitle,
    required bool instapay,
  }) {
    final AppCategory cat = categoryFor(row['category']?.toString());
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: instapay
                  ? bankLogoPlateColor(105,
                      dark: Theme.of(context).brightness == Brightness.dark)
                  : cat.color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: instapay
                // علامة الخدمة على الصف اللي جاي منها التحويل، زي ما البنك
                // بياخد علامته في باقي الصفوف — مش ادعاء ارتباط بأي حد.
                ? const BankLogo(
                    number: 105, height: 16, fallbackLetters: 'IPN')
                : Icon(cat.icon, color: cat.color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.secondaryText(context), fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MoneyText(
            '-${formatMoney(row['amount'] as num, withCurrency: false)}',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: AppColors.debit(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loadOlderButton() {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.tonalIcon(
          key: const Key('tx-load-older'),
          onPressed: _loadingMore ? null : () => unawaited(_loadOlder()),
          icon: const Icon(AppIcons.timer, size: 18),
          label: Text(_loadingMore ? 'بيحمّل معاملات أقدم…' : 'حمّل معاملات أقدم'),
        ),
      ),
    );
  }
}
