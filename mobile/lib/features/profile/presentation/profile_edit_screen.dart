import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../onboarding/presentation/profile_form.dart';
import '../data/account_api.dart';
import '../data/profile_models.dart';

final profileProvider = FutureProvider.autoDispose<UserProfile>(
  (ref) => ref.watch(accountApiProvider).profile(),
);

class ProfileEditScreen extends ConsumerWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Bilgilerimi düzenle')),
      body: profile.when(
        loading: () => const AppLoading(),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ApiException.from(e).message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(profileProvider),
                  child: const Text('Tekrar dene'),
                ),
              ],
            ),
          ),
        ),
        data: (initial) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ProfileForm(
            initial: initial,
            submitLabel: 'Kaydet',
            onSubmit: (updated) async {
              try {
                await ref.read(accountApiProvider).saveProfile(updated);
                ref.invalidate(profileProvider);
                if (context.mounted) {
                  showMessage(context, 'Bilgilerin güncellendi.');
                  context.pop();
                }
              } on ApiException catch (e) {
                if (context.mounted) showMessage(context, e.message);
              }
            },
          ),
        ),
      ),
    );
  }
}
