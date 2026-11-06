import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/beedgetly_loader.dart';
import '../data/session_controller.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final Widget body = switch (session.status) {
          SessionStatus.firebaseMissing => _Message(
              icon: Icons.settings_suggest_outlined,
              title: 'Firebase yapılandırılmadı',
              message: 'mobile klasöründe `flutterfire configure` çalıştırıp uygulamayı '
                  'yeniden derle. Ayrıntılar README dosyasında.',
            ),
          SessionStatus.error => _Message(
              icon: Icons.cloud_off_outlined,
              title: 'Bağlantı kurulamadı',
              message: session.error ?? 'Beklenmeyen bir hata oluştu.',
              action: FilledButton(onPressed: session.refresh, child: const Text('Tekrar dene')),
              secondary: TextButton(onPressed: session.signOut, child: const Text('Çıkış yap')),
            ),
          _ => Semantics(label: 'Yükleniyor', child: const BeedgetlyLoader()),
        };

        return Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    body,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.secondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: colors.textMuted),
          const SizedBox(height: 16),
          Text(title, style: text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: colors.textMuted),
          ),
          if (action != null) ...[const SizedBox(height: 24), action!],
          if (secondary != null) ...[const SizedBox(height: 8), secondary!],
        ],
      ),
    );
  }
}
