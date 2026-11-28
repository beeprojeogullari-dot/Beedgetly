import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../data/session_controller.dart';
import 'consent_checkbox.dart';
import 'username_field.dart';

/// Shown when a Firebase account exists but registration with the backend never finished.
class ClaimUsernameScreen extends ConsumerStatefulWidget {
  const ClaimUsernameScreen({super.key});

  @override
  ConsumerState<ClaimUsernameScreen> createState() => _ClaimUsernameScreenState();
}

class _ClaimUsernameScreenState extends ConsumerState<ClaimUsernameScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  ConsentChoices _consents = const ConsentChoices();
  bool _loading = false;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!await confirmRegistrationConsents(context, _consents) || !mounted) return;
    setState(() => _loading = true);
    try {
      await ref.read(sessionProvider).claimUsername(
            normalizeUsername(_username.text),
            commercialMessages: _consents.commercial,
          );
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Kaydını tamamla',
      subtitle: 'Hesabın oluşturuldu ama kayıt yarım kaldı. Bir kullanıcı adı seçerek devam et.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            UsernameField(controller: _username, onCheckChanged: (_) {}),
            const SizedBox(height: 16),
            ConsentChecklist(
              value: _consents,
              onChanged: (v) => setState(() => _consents = v),
            ),
            const SizedBox(height: 16),
            LoadingButton(label: 'Devam et', loading: _loading, onPressed: _submit),
            const SizedBox(height: 16),
            TextButton(
              onPressed: _loading ? null : () => ref.read(sessionProvider).signOut(),
              child: const Text('Çıkış yap'),
            ),
          ],
        ),
      ),
    );
  }
}
