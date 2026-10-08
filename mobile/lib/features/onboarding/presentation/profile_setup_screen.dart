import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../auth/data/session_controller.dart';
import '../../profile/data/account_api.dart';
import 'profile_form.dart';

/// Mandatory after first sign-in; the router keeps the user here until it is saved.
class ProfileSetupScreen extends ConsumerWidget {
  const ProfileSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      canPop: false,
      child: AuthScaffold(
        title: 'Profilini tamamla',
        subtitle: 'Bu bilgiler sana özel, gelirine oranlı tavsiyeler üretmek için kullanılır. '
            'Bunları daha sonra Profil ekranından değiştirebilirsin.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileForm(
              submitLabel: 'Kaydet ve başla',
              onSubmit: (profile) async {
                try {
                  await ref.read(accountApiProvider).saveProfile(profile);
                  ref.read(sessionProvider).profileSaved();
                } on ApiException catch (e) {
                  if (context.mounted) showMessage(context, e.message);
                }
              },
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => ref.read(sessionProvider).signOut(),
              child: const Text('Çıkış yap'),
            ),
          ],
        ),
      ),
    );
  }
}
