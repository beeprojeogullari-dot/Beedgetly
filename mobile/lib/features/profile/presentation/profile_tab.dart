import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../auth/data/session_controller.dart';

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
        if (me == null) return const Center(child: CircularProgressIndicator());
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundColor: colors.surfaceAlt,
                child: Icon(Icons.person, size: 44, color: colors.primary),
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
            Text(
              '${me.coins} ${AppStrings.currencyName}',
              textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(color: colors.primary),
            ),
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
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
    final matches = _controller.text.trim().toLowerCase() == widget.username;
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
