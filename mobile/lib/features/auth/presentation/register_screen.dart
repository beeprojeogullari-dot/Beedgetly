import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../data/firebase_errors.dart';
import '../data/session_controller.dart';
import 'consent_checkbox.dart';
import 'password_field.dart';
import 'username_field.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordAgain = TextEditingController();
  UsernameCheck _usernameCheck = UsernameCheck.idle;
  ConsentChoices _consents = const ConsentChoices();
  bool _loading = false;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _passwordAgain.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_usernameCheck == UsernameCheck.checking) {
      showMessage(context, 'Kullanıcı adı kontrol ediliyor, bir saniye bekle.');
      return;
    }
    if (!await confirmRegistrationConsents(context, _consents) || !mounted) return;
    setState(() => _loading = true);
    try {
      await ref.read(sessionProvider).signUp(
            email: _email.text,
            password: _password.text,
            username: normalizeUsername(_username.text),
            commercialMessages: _consents.commercial,
          );
    } on FirebaseAuthException catch (e) {
      if (mounted) showMessage(context, firebaseErrorMessage(e));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) showMessage(context, firebaseErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Kayıt ol',
      subtitle: 'Ad ve soyad istemiyoruz. Bir kullanıcı adı yeterli.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            UsernameField(
              controller: _username,
              onCheckChanged: (check) => _usernameCheck = check,
            ),
            const SizedBox(height: 16),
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
            PasswordField(
              controller: _password,
              validator: (v) => (v ?? '').length < 8 ? 'Şifre en az 8 karakter olmalı.' : null,
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _passwordAgain,
              label: 'Şifre tekrarı',
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (v) => v != _password.text ? 'Şifreler eşleşmiyor.' : null,
            ),
            const SizedBox(height: 16),
            ConsentChecklist(
              value: _consents,
              onChanged: (v) => setState(() => _consents = v),
            ),
            const SizedBox(height: 16),
            LoadingButton(label: 'Hesap oluştur', loading: _loading, onPressed: _submit),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _loading ? null : () => context.go('/login'),
              child: const Text('Zaten hesabın var mı? Giriş yap'),
            ),
          ],
        ),
      ),
    );
  }
}
