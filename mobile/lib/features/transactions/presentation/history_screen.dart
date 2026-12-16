import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../data/category_style.dart';
import '../data/transaction_api.dart';
import '../data/transaction_models.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String? _kind;
  String? _categoryId;
  DateTime? _from;
  DateTime? _to;
  List<CategoryItem> _categories = [];
  List<TransactionItem> _items = [];
  Money _income = Money.fromKurus(0);
  Money _expense = Money.fromKurus(0);
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  List<CategoryItem> get _categoryChoices {
    return _categories.where((item) => _kind == null || item.kind == _kind).toList();
  }

  Future<void> _load() async {
    final loadId = ++_loadId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(transactionApiProvider);
      final page = await api.list(from: _from, to: _to, kind: _kind, categoryId: _categoryId, limit: 30);
      final categories = await api.categories();
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _items = page.items;
        _income = page.income;
        _expense = page.expense;
        _cursor = page.nextCursor;
        _categories = categories;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final loadId = _loadId;
    final cursor = _cursor;
    if (cursor == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(transactionApiProvider).list(
            from: _from,
            to: _to,
            kind: _kind,
            categoryId: _categoryId,
            limit: 30,
            cursor: cursor,
          );
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _items = [..._items, ...page.items];
        _cursor = page.nextCursor;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || loadId != _loadId) return;
      setState(() => _loadingMore = false);
      showMessage(context, ApiException.from(error).message);
    }
  }

  Future<void> _pickRange() async {
    final today = dateOnly(DateTime.now());
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: _from != null && _to != null ? DateTimeRange(start: _from!, end: _to!) : null,
      helpText: 'Tarih aralığı',
      saveText: 'Uygula',
      cancelText: 'Vazgeç',
    );
    if (range == null) return;
    setState(() {
      _from = dateOnly(range.start);
      _to = dateOnly(range.end);
    });
    await _load();
  }

  Future<void> _open(TransactionItem item) async {
    final changed = await context.push<bool>('/transactions/${item.id}', extra: item);
    if (changed == true) await _load();
  }

  Future<bool> _confirmDelete(TransactionItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İşlemi sil'),
        content: Text('${item.category.name} · ${item.amount.format()} kalıcı olarak silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    try {
      await ref.read(transactionApiProvider).deleteTransaction(item.id);
      notifyTransactionsChanged(ref);
      return true;
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rangeLabel = _from == null || _to == null
        ? 'Tüm tarihler'
        : '${formatDateTr(_from!)} – ${formatDateTr(_to!)}';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Geçmiş',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
        ),
        actions: [
          IconButton(
            tooltip: 'İşlem ekle',
            onPressed: () async {
              final changed = await context.push<bool>('/transactions/new');
              if (changed == true) await _load();
            },
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('Tümü')),
                    ButtonSegment(value: 'income', label: Text('Gelir')),
                    ButtonSegment(value: 'expense', label: Text('Gider')),
                  ],
                  selected: {_kind ?? 'all'},
                  onSelectionChanged: (value) {
                    final next = value.first == 'all' ? null : value.first;
                    setState(() {
                      _kind = next;
                      if (_categoryId != null && !_categoryChoices.any((item) => item.id == _categoryId)) {
                        _categoryId = null;
                      }
                    });
                    _load();
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickRange,
                        icon: const Icon(Icons.date_range),
                        label: Text(rangeLabel, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    if (_from != null)
                      IconButton(
                        tooltip: 'Aralığı temizle',
                        onPressed: () {
                          setState(() {
                            _from = null;
                            _to = null;
                          });
                          _load();
                        },
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                DropdownButton<String?>(
                  isExpanded: true,
                  value: _categoryChoices.any((item) => item.id == _categoryId) ? _categoryId : null,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Tüm kategoriler')),
                    for (final category in _categoryChoices)
                      DropdownMenuItem(value: category.id, child: Text(category.name)),
                  ],
                  onChanged: (value) {
                    setState(() => _categoryId = value);
                    _load();
                  },
                ),
              ],
            ),
          ),
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  _Total(label: 'Gelir', value: _income, color: colors.income),
                  _Total(label: 'Gider', value: _expense, color: colors.expense),
                  _Total(
                    label: 'Net Bakiye',
                    value: _income - _expense,
                    color: (_income - _expense).kurus >= 0 ? colors.income : colors.expense,
                  ),
                ],
              ),
            ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const AppLoading();
    if (_error != null) return AppErrorView(message: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return const AppEmpty(icon: Icons.receipt_long_outlined, message: 'Bu aralıkta işlem yok.');
    }

    final groups = <String, List<TransactionItem>>{};
    for (final item in _items) {
      groups.putIfAbsent(formatIsoDate(item.occurredOn), () => []).add(item);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(
              formatDateTr(entry.value.first.occurredOn),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: context.colors.textMuted),
            ),
          ),
          for (final item in entry.value)
            Dismissible(
              key: ValueKey(item.id),
              direction: DismissDirection.endToStart,
              confirmDismiss: (_) => _confirmDelete(item),
              onDismissed: (_) {
                setState(() {
                  _items = [for (final current in _items) if (current.id != item.id) current];
                  if (item.isIncome) {
                    _income = Money.fromKurus(_income.kurus - item.amount.kurus);
                  } else {
                    _expense = Money.fromKurus(_expense.kurus - item.amount.kurus);
                  }
                });
              },
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(
                  color: context.colors.expense,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.delete_outline, color: context.colors.textPrimary),
              ),
              child: Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => _open(item),
                  leading: CircleAvatar(
                    backgroundColor: context.colors.surfaceAlt,
                    child: Icon(categoryIcon(item.category.icon), color: item.category.color),
                  ),
                  title: Text(item.category.name),
                  subtitle: item.note == null
                      ? null
                      : Text(item.note!, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text(
                    '${item.isIncome ? '+' : '−'}${item.amount.format()}',
                    style: TextStyle(
                      color: item.isIncome ? context.colors.income : context.colors.expense,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
        if (_cursor != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
              onPressed: _loadingMore ? null : _loadMore,
              child: _loadingMore
                  ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Daha fazla'),
            ),
          ),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color});

  final String label;
  final Money value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: TextStyle(color: context.colors.textMuted, fontSize: 12)),
          const SizedBox(height: 2),
          Text(value.format(), style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
