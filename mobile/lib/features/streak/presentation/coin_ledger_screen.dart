import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_client.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/coin_amount.dart';
import '../data/streak_api.dart';
import '../data/streak_models.dart';

class CoinLedgerScreen extends ConsumerStatefulWidget {
  const CoinLedgerScreen({super.key});

  @override
  ConsumerState<CoinLedgerScreen> createState() => _CoinLedgerScreenState();
}

class _CoinLedgerScreenState extends ConsumerState<CoinLedgerScreen> {
  final _items = <LedgerEntry>[];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _load(reset: true));
  }

  Future<void> _load({required bool reset}) async {
    setState(() {
      _loading = reset && _items.isEmpty;
      _loadingMore = !reset;
      if (reset) _error = null;
    });
    try {
      final page = await ref.read(streakApiProvider).ledger(cursor: reset ? null : _cursor);
      if (!mounted) return;
      setState(() {
        if (reset) {
          _items
            ..clear()
            ..addAll(page.items);
        } else {
          _items.addAll(page.items);
        }
        _cursor = page.nextCursor;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text('${AppStrings.currencyTitle} hareketleri')),
      body: _loading
          ? const AppLoading()
          : _error != null && _items.isEmpty
              ? AppErrorView(message: _error!, onRetry: () => _load(reset: true))
              : RefreshIndicator(
                  onRefresh: () => _load(reset: true),
                  child: _items.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 80),
                            AppEmpty(
                              icon: Icons.toll_outlined,
                              message: 'Henüz ${AppStrings.currencyName} hareketi yok. Günlük seri girişi burada görünür.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: _items.length + (_cursor == null ? 0 : 1),
                          separatorBuilder: (context, index) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            if (index == _items.length) {
                              return TextButton(
                                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
                                onPressed: _loadingMore ? null : () => _load(reset: false),
                                child: Text(_loadingMore ? 'Yükleniyor…' : 'Daha fazla'),
                              );
                            }
                            final item = _items[index];
                            final positive = item.delta > 0;
                            return Card(
                              child: ListTile(
                                title: Text(ledgerReasonLabel(item.reason)),
                                subtitle: Text(_when.format(item.createdAt)),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    CoinAmount(
                                      item.delta,
                                      signed: true,
                                      iconSize: 20,
                                      style: TextStyle(
                                        color: positive ? colors.income : colors.expense,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    CoinAmount(
                                      item.balanceAfter,
                                      iconSize: 18,
                                      style: TextStyle(color: colors.textMuted, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

final _when = DateFormat('dd.MM.yyyy HH:mm', 'tr');
