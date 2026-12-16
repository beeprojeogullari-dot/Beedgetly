import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:google_fonts/google_fonts.dart';

import 'core/notifications/notification_service.dart';
import 'core/offline.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/data/session_controller.dart';
import 'features/fixed_expenses/data/fixed_expense_api.dart';
import 'features/habits/data/habit_api.dart';
import 'features/market/data/market_api.dart';
import 'features/profile/data/account_api.dart';
import 'features/progress/data/progress_api.dart';
import 'features/reports/data/report_api.dart';
import 'features/streak/data/streak_api.dart';
import 'features/transactions/data/transaction_api.dart';
import 'firebase_options.dart';
import 'offline/offline_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr');
  await initializeDateFormatting('tr_TR');
  if (kOffline) GoogleFonts.config.allowRuntimeFetching = false;
  await NotificationService.instance.init();
  if (kOffline) {
    await OfflineStore.instance.load();
    runApp(
      ProviderScope(
        overrides: [
          firebaseReadyProvider.overrideWithValue(false),
          accountApiProvider.overrideWithValue(OfflineAccountApi(OfflineStore.instance)),
          transactionApiProvider.overrideWithValue(OfflineTransactionApi(OfflineStore.instance)),
          reportApiProvider.overrideWithValue(OfflineReportApi(OfflineStore.instance)),
          fixedExpenseApiProvider.overrideWithValue(OfflineFixedExpenseApi(OfflineStore.instance)),
          habitApiProvider.overrideWithValue(OfflineHabitApi(OfflineStore.instance)),
          marketApiProvider.overrideWithValue(OfflineMarketApi(OfflineStore.instance)),
          streakApiProvider.overrideWithValue(OfflineStreakApi(OfflineStore.instance)),
          progressApiProvider.overrideWithValue(OfflineProgressApi(OfflineStore.instance)),
          sessionProvider.overrideWith((ref) {
            final controller = SessionController.ready(
              api: ref.watch(accountApiProvider),
              me: OfflineStore.instance.me,
            );
            ref.onDispose(controller.dispose);
            return controller;
          }),
        ],
        child: const BeedgetlyApp(),
      ),
    );
    return;
  }

  var firebaseReady = false;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase başlatılamadı: $e');
  }

  runApp(
    ProviderScope(
      overrides: [firebaseReadyProvider.overrideWithValue(firebaseReady)],
      child: const BeedgetlyApp(),
    ),
  );
}

class BeedgetlyApp extends ConsumerWidget {
  const BeedgetlyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(appThemeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Beedgetly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.material(theme),
      darkTheme: AppTheme.material(theme),
      themeMode: ThemeMode.dark,
      builder: (context, child) {
        final gradient = theme.backgroundGradient;
        final page = child ?? const SizedBox.shrink();
        if (gradient == null) return page;
        return DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: page,
        );
      },
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
