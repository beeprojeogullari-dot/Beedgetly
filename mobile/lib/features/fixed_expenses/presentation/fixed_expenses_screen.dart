import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/notifications/reminder_sync.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../reports/data/report_models.dart';
import '../../transactions/data/category_style.dart';
import '../../transactions/data/transaction_api.dart';
import '../data/fixed_expense_api.dart';
import '../data/fixed_expense_models.dart';

class FixedExpensesScreen extends ConsumerStatefulWidget {
  const FixedExpensesScreen({super.key});

  @override
  ConsumerState<FixedExpensesScreen> createState() => _FixedExpensesScreenState();
}

class _FixedExpensesScreenState extends ConsumerState<FixedExpensesScreen> {
  FixedExpenseList? _list;
  String? _error;
  bool _loading = true;
  String? _payingId;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = _list == null;
      _error = null;
    });
    try {
      final list = await ref.read(fixedExpenseApiProvider).list();
      if (!mounted) return;
      setState(() {
        _list = list;
        _loading = false;
      });
      syncReminders(ref, force: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _pay(FixedExpenseItem item) async {
    final period = item.payablePeriod;
    if (period == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ödendi olarak işaretle'),
        content: Text('${item.amount.format()} tutarı ${_periodPhrase(period)} işlemi olarak kaydedilir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('İşaretle')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _payingId = item.id);
    try {
      await ref.read(fixedExpenseApiProvider).pay(item.id, period);
      if (!mounted) return;
      notifyTransactionsChanged(ref);
      showMessage(context, 'Gider kaydı oluşturuldu.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      showMessage(context, ApiException.from(error).message);
    } finally {
      if (mounted) setState(() => _payingId = null);
    }
  }

  Future<void> _delete(FixedExpenseItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kalemi sil'),
        content: Text('${item.name} silinsin mi? Daha önce oluşan kayıtlar durur.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(fixedExpenseApiProvider).delete(item.id);
      await _load();
    } catch (error) {
      if (!mounted) return;
      showMessage(context, ApiException.from(error).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Düzenli İşlemler',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
        ),
        actions: [
          IconButton(
            tooltip: 'Takvim',
            onPressed: () => context.push('/fixed-expenses/calendar'),
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Düzenli işlem ekle',
        onPressed: () async {
          final saved = await context.push<bool>('/fixed-expenses/new');
          if (saved == true) _load();
        },
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const AppLoading()
          : _error != null && _list == null
              ? AppErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      _Summary(list: _list!),
                      const SizedBox(height: 16),
                      if (_list!.items.isEmpty)
                        const AppEmpty(
                          icon: Icons.event_repeat_outlined,
                          message: 'Henüz düzenli işlem yok. Kira, fatura, maaş veya aidat ekleyebilirsin.',
                        )
                      else
                        for (final item in _list!.items)
                          _ExpenseTile(
                            item: item,
                            paying: _payingId == item.id,
                            onPay: () => _pay(item),
                            onDelete: () => _delete(item),
                            onEdit: () async {
                              final saved = await context.push<bool>('/fixed-expenses/${item.id}', extra: item);
                              if (saved == true) _load();
                            },
                          ),
                      if (_error != null) Text(_error!, style: TextStyle(color: colors.expense)),
                    ],
                  ),
                ),
    );
  }
}

String _periodPhrase(String period) {
  final parts = period.split('-');
  if (parts.length < 2) return period;
  final month = int.tryParse(parts[1]);
  if (month == null || month < 1 || month > 12) return period;
  if (parts.length == 3) {
    final day = int.tryParse(parts[2]);
    if (day != null) return '$day ${turkishMonths[month - 1]} ${parts[0]}';
  }
  return '${turkishMonths[month - 1]} ${parts[0]}';
}

class _Summary extends StatelessWidget {
  const _Summary({required this.list});

  final FixedExpenseList list;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final share = list.incomeShare;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text('Bu ay toplam', style: TextStyle(color: colors.textMuted, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(list.dueTotal.format(), style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text('Gelire oranı', style: TextStyle(color: colors.textMuted, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(
                    share == null ? '—' : formatShare(share),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: share != null && share > 0.5 ? colors.warning : colors.textPrimary,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({
    required this.item,
    required this.paying,
    required this.onPay,
    required this.onDelete,
    required this.onEdit,
  });

  final FixedExpenseItem item;
  final bool paying;
  final VoidCallback onPay;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final attentionColor = switch (item.attention) {
      'overdue' => colors.expense,
      'upcoming' => colors.warning,
      _ => null,
    };
    final attentionLabel = switch (item.attention) {
      'overdue' => 'Gecikti',
      'upcoming' => 'Yaklaşıyor',
      _ => null,
    };
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        onDelete();
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: colors.expense,
        child: Icon(Icons.delete_outline, color: colors.textPrimary),
      ),
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: onEdit,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(categoryIcon(item.category.icon), color: item.category.color),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: Theme.of(context).textTheme.titleSmall),
                          Text(
                            '${item.scheduleLabel} · ${item.category.name}',
                            style: TextStyle(color: colors.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      item.isIncome ? '+${item.amount.format()}' : item.amount.format(),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: item.isIncome ? colors.income : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (!item.isActive)
                      Text('Pasif', style: TextStyle(color: colors.textMuted))
                    else if (item.paid)
                      Text('Bu dönem ödendi', style: TextStyle(color: colors.income))
                    else if (attentionLabel != null)
                      Text(attentionLabel, style: TextStyle(color: attentionColor, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    if (item.autoRecord)
                      Text('Otomatik', style: TextStyle(color: colors.textMuted, fontWeight: FontWeight.w600))
                    else if (item.payablePeriod != null)
                      TextButton(
                        style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                        onPressed: paying ? null : onPay,
                        child: paying
                            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Ödendi'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
