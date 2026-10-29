import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../data/firebase_errors.dart';
import '../data/remembered_email.dart';
import '../data/session_controller.dart';
import 'password_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _ready = false;
  bool _askEmail = true;
  int _wrongAttempts = 0;
  String? _savedEmail;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadRemembered);
  }

  Future<void> _loadRemembered() async {
    final saved = await RememberedEmail.read();
    if (!mounted) return;
    setState(() {
      _savedEmail = saved;
      _askEmail = saved == null;
      if (saved != null) _email.text = saved;
      _ready = true;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _useAnotherAccount() async {
    await RememberedEmail.clear();
    if (!mounted) return;
    setState(() {
      _askEmail = true;
      _savedEmail = null;
      _email.clear();
      _password.clear();
      _wrongAttempts = 0;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final email = (_askEmail ? _email.text : _savedEmail ?? '').trim();
    setState(() => _loading = true);
    try {
      await ref.read(sessionProvider).signIn(email, _password.text);
    } catch (e) {
      if (!mounted) return;
      if (isCredentialMismatch(e)) {
        final next = _wrongAttempts + 1;
        setState(() {
          _wrongAttempts = next;
          if (next >= 2) _askEmail = true;
        });
        showMessage(
          context,
          next >= 2
              ? 'Şifre iki kez tutmadı. Devam etmek için e-postanı da gir.'
              : firebaseErrorMessage(e),
        );
      } else {
        showMessage(context, firebaseErrorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ResetPasswordDialog(initialEmail: _email.text),
    );
    if (email == null || !mounted) return;
    try {
      await ref.read(sessionProvider).sendPasswordReset(email);
      if (mounted) {
        showMessage(context, 'Şifre sıfırlama bağlantısı $email adresine gönderildi.');
      }
    } catch (e) {
      if (mounted) showMessage(context, firebaseErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showLogo: true,
      title: 'Giriş yap',
      subtitle: _askEmail
          ? 'Bütçeni takip etmeye kaldığın yerden devam et.'
          : 'Bu cihazdaki hesabın için şifreni gir.',
      child: !_ready
          ? const AppLoading()
          : Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_askEmail) ...[
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: validateEmail,
                decoration: const InputDecoration(
                  labelText: 'E-posta',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
              ),
              const SizedBox(height: 16),
            ] else ...[
              Text(
                _savedEmail ?? '',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _loading ? null : _useAnotherAccount,
                  child: const Text('Başka hesapla gir'),
                ),
              ),
            ],
            PasswordField(
              controller: _password,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (v) => (v ?? '').isEmpty ? 'Şifre gerekli.' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _forgotPassword, child: const Text('Şifremi unuttum')),
            ),
            const SizedBox(height: 8),
            LoadingButton(label: 'Giriş yap', loading: _loading, onPressed: _submit),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _loading ? null : () => context.go('/register'),
              child: const Text('Hesabın yok mu? Kayıt ol'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _send() {
    if (_formKey.currentState!.validate()) Navigator.of(context).pop(_email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Şifreni sıfırla'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          validator: validateEmail,
          onFieldSubmitted: (_) => _send(),
          decoration: const InputDecoration(labelText: 'E-posta'),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Vazgeç')),
        TextButton(onPressed: _send, child: const Text('Bağlantı gönder')),
      ],
    );
  }
}
