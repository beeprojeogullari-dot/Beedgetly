import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../data/market_api.dart';
import '../data/market_models.dart';
import 'market_style.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inventory = ref.watch(inventoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Envanterim')),
      body: inventory.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorView(
          message: ApiException.from(error).message,
          onRetry: () => ref.invalidate(inventoryProvider),
        ),
        data: (data) {
          if (data.items.isEmpty) {
            return const AppEmpty(icon: Icons.inventory_2_outlined, message: 'Henüz öğen yok.');
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: data.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = data.items[index];
              return ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: context.colors.surface,
                leading: Icon(marketIcon(item.assetKey), color: context.colors.primary),
                title: Text(item.name),
                subtitle: Text(item.equipped ? 'Kullanılıyor' : 'Sahipsin'),
                trailing: item.equipped && item.type != 'badge'
                    ? null
                    : TextButton(
                        onPressed: () => _equip(context, ref, item),
                        child: Text(item.equipped ? 'Çıkar' : 'Kullan'),
                      ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _equip(BuildContext context, WidgetRef ref, MarketItem item) async {
    try {
      final inventory = await ref.read(marketApiProvider).equip(slot: item.type, itemId: item.id);
      final theme = inventory.theme?.code;
      if (theme != null) await ref.read(appThemeProvider.notifier).setThemeCode(theme);
      ref.invalidate(inventoryProvider);
    } on ApiException catch (error) {
      if (context.mounted) showMessage(context, error.message);
    }
  }
}
