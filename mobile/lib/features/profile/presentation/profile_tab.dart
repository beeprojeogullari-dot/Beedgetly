import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../../core/widgets/coin_amount.dart';
import '../../market/data/market_api.dart';
import '../../market/data/market_models.dart';
import '../../market/presentation/market_style.dart';
import '../../auth/data/session_controller.dart';
import '../../auth/presentation/username_field.dart';

class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref, String username) async {
    final first = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hesabını silmek istiyor musun?'),
        content: const Text(
          'Hesabın ve tüm kayıtların (işlemler, profil bilgileri, coin ve envanter) kalıcı olarak '
          'silinir. Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Devam et')),
        ],
      ),
    );
    if (first != true || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDeleteDialog(username: username),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(sessionProvider).deleteAccount();
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final me = session.me;
        if (me == null) return const AppLoading();
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: EquippedAvatar(
                avatarKey: ref.watch(inventoryProvider).asData?.value.avatar?.assetKey,
                frameKey: ref.watch(inventoryProvider).asData?.value.frame?.assetKey,
              ),
            ),
            const SizedBox(height: 16),
            Text('@${me.username}', textAlign: TextAlign.center, style: text.headlineSmall),
            const SizedBox(height: 4),
            Text(
              me.email,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: 8),
            Center(
              child: CoinAmount(
                me.coins,
                iconSize: 35,
                style: text.titleMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 12),
            _Cosmetics(inventory: ref.watch(inventoryProvider).asData?.value),
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.emoji_events_outlined),
                    title: const Text('Başarımlarım'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/achievements'),
                  ),
                  Divider(height: 1, color: colors.border),
                  ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: const Text('Envanterim'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/inventory'),
                  ),
                  Divider(height: 1, color: colors.border),
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Bilgilerimi düzenle'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/profile/edit'),
                  ),
                  Divider(height: 1, color: colors.border),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Çıkış yap'),
                    onTap: session.signOut,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: Icon(Icons.delete_forever_outlined, color: colors.expense),
                title: Text('Hesabı sil', style: TextStyle(color: colors.expense)),
                onTap: () => _deleteAccount(context, ref, me.username),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Cosmetics extends StatelessWidget {
  const _Cosmetics({required this.inventory});

  final Inventory? inventory;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final streak = inventory?.streakIcon;
    final badges = inventory?.badges ?? const <MarketItem>[];
    return Column(
      children: [
        if (streak != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(marketIcon(streak.assetKey), color: colors.primary, size: 20),
              const SizedBox(width: 6),
              Text(streak.name, style: TextStyle(color: colors.textMuted)),
            ],
          ),
        if (badges.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final badge in badges)
                Icon(marketIcon(badge.assetKey), color: colors.primary, semanticLabel: badge.name),
            ],
          ),
        ],
      ],
    );
  }
}

class _ConfirmDeleteDialog extends StatefulWidget {
  const _ConfirmDeleteDialog({required this.username});

  final String username;

  @override
  State<_ConfirmDeleteDialog> createState() => _ConfirmDeleteDialogState();
}

class _ConfirmDeleteDialogState extends State<_ConfirmDeleteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = normalizeUsername(_controller.text) == widget.username;
    return AlertDialog(
      title: const Text('Son onay'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Onaylamak için kullanıcı adını yaz: ${widget.username}'),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Kullanıcı adı'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        TextButton(
          onPressed: matches ? () => Navigator.pop(context, true) : null,
          style: TextButton.styleFrom(foregroundColor: context.colors.expense),
          child: const Text('Hesabımı kalıcı olarak sil'),
        ),
      ],
    );
  }
}
