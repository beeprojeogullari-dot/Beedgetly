import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/login_placeholder.dart';
import '../../features/home/presentation/home_shell.dart';
import '../../features/onboarding/presentation/profile_setup_placeholder.dart';
import 'auth_gate.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final gate = ref.watch(authGateProvider);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: gate,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (!gate.signedIn) {
        return loc == '/login' ? null : '/login';
      }
      if (!gate.profileCompleted) {
        return loc == '/profile-setup' ? null : '/profile-setup';
      }
      if (loc == '/login' || loc == '/profile-setup') {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginPlaceholder()),
      GoRoute(
        path: '/profile-setup',
        builder: (context, state) => const ProfileSetupPlaceholder(),
      ),
      GoRoute(path: '/', builder: (context, state) => const HomeShell()),
    ],
  );
});
