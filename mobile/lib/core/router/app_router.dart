import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/data/session_controller.dart';
import '../../features/auth/presentation/claim_username_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/fixed_expenses/data/fixed_expense_models.dart';
import '../../features/fixed_expenses/presentation/fixed_expense_form_screen.dart';
import '../../features/fixed_expenses/presentation/fixed_expense_calendar_screen.dart';
import '../../features/fixed_expenses/presentation/fixed_expenses_screen.dart';
import '../../features/habits/data/habit_models.dart';
import '../../features/habits/presentation/habit_log_form_screen.dart';
import '../../features/habits/presentation/habit_type_form_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/home/presentation/home_shell.dart';
import '../../features/market/presentation/inventory_screen.dart';
import '../../features/progress/presentation/advice_screen.dart';
import '../../features/progress/presentation/progress_screens.dart';
import '../../features/streak/presentation/coin_ledger_screen.dart';
import '../../features/streak/presentation/streak_screen.dart';
import '../../features/onboarding/presentation/profile_setup_screen.dart';
import '../../features/profile/presentation/profile_edit_screen.dart';
import '../../features/transactions/data/transaction_models.dart';
import '../../features/transactions/presentation/history_screen.dart';
import '../../features/transactions/presentation/transaction_form_screen.dart';

const _authRoutes = {'/login', '/register'};

String? sessionRedirect(SessionStatus status, String location, {bool pendingWelcome = false}) {
  String? only(String target) => location == target ? null : target;

  return switch (status) {
    SessionStatus.loading || SessionStatus.error || SessionStatus.firebaseMissing => only('/splash'),
    SessionStatus.signedOut => _authRoutes.contains(location) ? null : '/login',
    SessionStatus.needsUsername => only('/claim-username'),
    SessionStatus.needsProfile => only('/profile-setup'),
    SessionStatus.ready when pendingWelcome => only('/welcome'),
    SessionStatus.ready => const {'/splash', '/login', '/register', '/claim-username', '/profile-setup', '/welcome'}
            .contains(location)
        ? '/'
        : null,
  };
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(sessionProvider);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: session,
    redirect: (context, state) =>
        sessionRedirect(session.status, state.matchedLocation, pendingWelcome: session.pendingWelcome),
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      GoRoute(path: '/claim-username', builder: (context, state) => const ClaimUsernameScreen()),
      GoRoute(path: '/profile-setup', builder: (context, state) => const ProfileSetupScreen()),
      GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeShell(),
        routes: [
          GoRoute(path: 'profile/edit', builder: (context, state) => const ProfileEditScreen()),
          GoRoute(path: 'history', builder: (context, state) => const HistoryScreen()),
          GoRoute(path: 'transactions/new', builder: (context, state) => const TransactionFormScreen()),
          GoRoute(
            path: 'transactions/:id',
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! TransactionItem) return const MissingTransactionScreen();
              return TransactionFormScreen(existing: extra);
            },
          ),
          GoRoute(path: 'fixed-expenses', builder: (context, state) => const FixedExpensesScreen()),
          GoRoute(path: 'fixed-expenses/calendar', builder: (context, state) => const FixedExpenseCalendarScreen()),
          GoRoute(path: 'fixed-expenses/new', builder: (context, state) => const FixedExpenseFormScreen()),
          GoRoute(
            path: 'fixed-expenses/:id',
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! FixedExpenseItem) return const MissingFixedExpenseScreen();
              return FixedExpenseFormScreen(existing: extra);
            },
          ),
          GoRoute(path: 'streak', builder: (context, state) => const StreakScreen()),
          GoRoute(path: 'coins', builder: (context, state) => const CoinLedgerScreen()),
          GoRoute(path: 'inventory', builder: (context, state) => const InventoryScreen()),
          GoRoute(path: 'milestones', builder: (context, state) => const MilestoneScreen()),
          GoRoute(path: 'achievements', builder: (context, state) => const AchievementsScreen()),
          GoRoute(path: 'advice', builder: (context, state) => const AdviceScreen()),
          GoRoute(path: 'habits', builder: (context, state) => const HabitsScreen()),
          GoRoute(path: 'habits/types/new', builder: (context, state) => const HabitTypeFormScreen()),
          GoRoute(path: 'habits/logs/new', builder: (context, state) => const HabitLogFormScreen()),
          GoRoute(
            path: 'habits/logs/:id',
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! HabitLogItem) return const MissingHabitLogScreen();
              return HabitLogFormScreen(existing: extra);
            },
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
