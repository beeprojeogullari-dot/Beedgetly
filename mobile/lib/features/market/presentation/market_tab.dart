import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../auth/data/session_controller.dart';
import '../../progress/data/progress_api.dart';
import '../data/market_api.dart';
import '../data/market_models.dart';
import 'market_style.dart';

class MarketTab extends ConsumerStatefulWidget {
  const MarketTab({super.key, required this.active});

  final bool active;

  @override
  ConsumerState<MarketTab> createState() => _MarketTabState();
}

class _MarketTabState extends ConsumerState<MarketTab> {
  static const _kinds = [
    ('theme', 'Temalar'),
    ('frame', 'Çerçeveler'),
    ('avatar', 'Fotoğraflar'),
    ('badge', 'Rozetler'),
    ('streak_icon', 'Simgeler'),
  ];

  String _kind = 'theme';
  List<MarketItem> _items = [];
  bool _loading = false;
  String? _error;
  bool _loaded = false;

  @override
  void didUpdateWidget(MarketTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_loaded) _load();
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref.read(marketApiProvider).items(type: _kind);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _loaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _selectKind(String kind) async {
    if (kind == _kind) return;
    setState(() => _kind = kind);
    await _load();
  }

  Future<void> _buy(MarketItem item) async {
    final coins = ref.read(sessionProvider).me?.coins ?? 0;
    final name = AppStrings.currencyName;
    if (coins < item.price) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Eksik coin'),
          content: Text(
            '${item.name} ${item.price} $name. Sende $coins $name var.\n\n'
            'Coin, günlük seri girişleri ve başarımlarla kazanılır.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam')),
          ],
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.name),
        content: Text('${item.price} $name harcanacak. Onaylıyor musun?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Satın al')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final result = await ref.read(marketApiProvider).purchase(item.id);
      ref.read(sessionProvider).setCoins(result.coins);
      ref.invalidate(inventoryProvider);
      notifyProgressChanged(ref);
      if (mounted) showMessage(context, '${item.name} senin.');
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.code == 'insufficient_coins') {
        showMessage(context, 'Yeterli coin yok. Coin, günlük seri girişleri ve başarımlarla kazanılır.');
      } else {
        showMessage(context, error.message);
      }
    }
  }

  Future<void> _equip(MarketItem item) async {
    try {
      final inventory = await ref.read(marketApiProvider).equip(slot: item.type, itemId: item.id);
      ref.invalidate(inventoryProvider);
      final theme = inventory.theme?.code;
      if (theme != null) await ref.read(appThemeProvider.notifier).setThemeCode(theme);
      if (mounted) {
        final removed = item.type == 'badge' && !inventory.badges.any((badge) => badge.id == item.id);
        showMessage(context, removed ? '${item.name} çıkarıldı.' : '${item.name} kuşanıldı.');
      }
      await _load();
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              for (final (value, label) in _kinds)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _kind == value,
                    onSelected: (_) => _selectKind(value),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const AppLoading()
              : _error != null
                  ? AppErrorView(message: _error!, onRetry: _load)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _items.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: const [
                                SizedBox(height: 48),
                                AppEmpty(icon: Icons.storefront_outlined, message: 'Bu sekmede öğe yok.'),
                              ],
                            )
                          : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) => _Card(
                          item: _items[index],
                          colors: colors,
                          onBuy: () => _buy(_items[index]),
                          onEquip: () => _equip(_items[index]),
                        ),
                      ),
                    ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.item,
    required this.colors,
    required this.onBuy,
    required this.onEquip,
  });

  final MarketItem item;
  final AppColors colors;
  final VoidCallback onBuy;
  final VoidCallback onEquip;

  @override
  Widget build(BuildContext context) {
    final name = AppStrings.currencyName;
    final label = !item.owned
        ? 'Satın al'
        : item.equipped
            ? (item.type == 'badge' ? 'Çıkar' : 'Kullanılıyor')
            : 'Kullan';
    final enabled = !item.owned || item.type == 'badge' || !item.equipped;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            _Preview(item: item),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    item.price == 0 ? 'Ücretsiz' : '${item.price} $name',
                    style: TextStyle(color: colors.primary),
                  ),
                  if (item.type == 'streak_icon')
                    Text('3 aşama', style: TextStyle(color: colors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            item.owned && item.type != 'badge' && item.equipped
                ? Text(label, style: TextStyle(color: colors.textMuted))
                : FilledButton(
                    onPressed: enabled ? (item.owned ? onEquip : onBuy) : null,
                    child: Text(label),
                  ),
          ],
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.item});

  final MarketItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (item.type == 'theme') {
      final theme = AppColors.byCode(item.code);
      return Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: theme.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.primary, width: 2),
        ),
      );
    }
    return CircleAvatar(
      radius: 28,
      backgroundColor: item.type == 'frame' ? frameColor(colors, item.assetKey) : colors.surfaceAlt,
      child: Icon(marketIcon(item.assetKey), color: colors.primary),
    );
  }
}
