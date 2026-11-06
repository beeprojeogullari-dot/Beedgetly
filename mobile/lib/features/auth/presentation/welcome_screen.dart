import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/beedgetly_loader.dart';
import '../data/session_controller.dart';

/// Plays one loop of the bee animation after sign-in or sign-up, then opens the home screen.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  static const duration = Duration(milliseconds: 2600);

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(WelcomeScreen.duration, () => ref.read(sessionProvider).finishWelcome());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Hesabın hazırlanıyor',
      child: const BeedgetlyLoaderScreen(),
    );
  }
}
