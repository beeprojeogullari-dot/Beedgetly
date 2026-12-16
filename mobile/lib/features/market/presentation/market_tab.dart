import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../../core/widgets/coin_amount.dart';
import '../../../core/widgets/depth_button.dart';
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
    final kind = _kind;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref.read(marketApiProvider).items(type: kind);
      if (!mounted || kind != _kind) return;
      setState(() {
        _items = items;
        _loading = false;
        _loaded = true;
      });
    } catch (error) {
      if (!mounted || kind != _kind) return;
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
        title: Text(item.name, style: const TextStyle(color: Colors.white)),
        content: Text(
          '${item.price} $name harcanacak. Onaylıyor musun?',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Satın al'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final result = await ref.read(marketApiProvider).purchase(item.id);
      ref.read(sessionProvider).setCoins(result.coins);
      ref.invalidate(inventoryProvider);
      notifyProgressChanged(ref);
      if (!mounted) return;
      setState(() {
        _items = [
          for (final current in _items)
            if (current.id == result.item.id) result.item else current,
        ];
      });
      showMessage(context, '${item.name} senin.');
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
      if (!mounted) return;
      setState(() {
        _items = [for (final current in _items) _withEquip(current, inventory)];
      });
      final removed = item.type == 'badge' && !inventory.badges.any((badge) => badge.id == item.id);
      showMessage(context, removed ? '${item.name} çıkarıldı.' : '${item.name} kuşanıldı.');
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (value, label) in _kinds)
                DepthButton(
                  label: label,
                  selected: _kind == value,
                  onPressed: () => _selectKind(value),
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
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 128),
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

MarketItem _withEquip(MarketItem item, Inventory inventory) {
  final equipped = switch (item.type) {
    'theme' => inventory.theme?.id == item.id,
    'frame' => inventory.frame?.id == item.id,
    'avatar' => inventory.avatar?.id == item.id,
    'streak_icon' => inventory.streakIcon?.id == item.id,
    'badge' => inventory.badges.any((badge) => badge.id == item.id),
    _ => item.equipped,
  };
  return equipped == item.equipped ? item : item.copyWith(equipped: equipped);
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
    final label = !item.owned
        ? 'Satın al'
        : item.equipped
            ? (item.type == 'badge' ? 'Çıkar' : 'Kullanılıyor')
            : 'Kullan';
    final enabled = !item.owned || item.type == 'badge' || !item.equipped;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _Preview(item: item),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      item.price == 0
                          ? Text('Ücretsiz', style: TextStyle(color: colors.primary))
                          : CoinAmount(
                              item.price,
                              style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
                            ),
                      if (item.type == 'streak_icon')
                        Text('3 aşama', style: TextStyle(color: colors.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DepthButton(
              label: label,
              expand: true,
              selected: enabled,
              onPressed: enabled ? (item.owned ? onEquip : onBuy) : null,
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
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.backgroundGradient == null ? theme.background : null,
          gradient: theme.backgroundGradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.primary, width: 2),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.primary,
            borderRadius: BorderRadius.circular(8),
          ),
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
