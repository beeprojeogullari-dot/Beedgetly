import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/notifications/reminder_sync.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../../core/widgets/coin_amount.dart';
import '../../../core/widgets/depth_button.dart';
import '../../auth/data/session_controller.dart';
import '../../market/data/market_api.dart';
import '../../market/presentation/market_tab.dart';
import '../../profile/presentation/profile_tab.dart';
import '../../progress/data/progress_api.dart';
import '../../progress/data/progress_models.dart';
import '../../reports/presentation/reports_tab.dart';
import '../../streak/presentation/streak_prompt.dart';
import 'home_tab.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  Set<String>? _seenAchievements;

  static const _titles = ['Ana Sayfa', 'Raporlar', 'Pazar', 'Profil'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationService.instance.onOpen = _openReminder;
    Future.microtask(() {
      if (!mounted) return;
      recordDailyCheckIn(context, ref);
      syncReminders(ref);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) syncReminders(ref);
  }

  void _openReminder(String payload) {
    if (!mounted) return;
    switch (payload) {
      case 'reports':
        setState(() => _index = 1);
      case 'fixed':
        context.push('/fixed-expenses');
      default:
        context.push('/streak');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final session = ref.watch(sessionProvider);
    ref.listen(inventoryProvider, (_, next) {
      final code = next.asData?.value.theme?.code;
      if (code != null) ref.read(appThemeProvider.notifier).setThemeCode(code);
    });
    ref.listen(achievementsProvider, (_, next) {
      final list = next.asData?.value;
      if (list == null) return;
      ref.read(sessionProvider).setCoins(list.coins);
      _celebrate(list);
    });
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_index],
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
        ),
        actions: [
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => TextButton(
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
              onPressed: session.me == null ? null : () => context.push('/coins'),
              child: CoinAmount(
                session.me?.coins ?? 0,
                iconSize: 42,
                style: TextStyle(color: AppColors.darkGold.primary, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          HomeTab(onOpenReports: () => setState(() => _index = 1)),
          ReportsTab(active: _index == 1),
          MarketTab(active: _index == 2),
          const ProfileTab(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Tooltip(
        message: 'İşlem ekle',
        child: DepthButton(
          icon: Icons.add,
          circular: true,
          semanticLabel: 'İşlem ekle',
          onPressed: () => context.push('/transactions/new'),
        ),
      ),
      bottomNavigationBar: CustomPaint(
        foregroundPainter: _BarOutline(colors.accentOutline),
        child: BottomAppBar(
          shape: const CircularNotchedRectangle(),
          notchMargin: _notchMargin,
          padding: EdgeInsets.zero,
          height: 84,
          child: Row(
            children: [
              for (final (i, icon) in const [
                (0, Icons.home_outlined),
                (1, Icons.bar_chart_outlined),
              ])
                _NavItem(
                  icon: icon,
                  label: _titles[i],
                  selected: _index == i,
                  onTap: () => setState(() => _index = i),
                ),
              const SizedBox(width: 72),
              for (final (i, icon) in const [
                (2, Icons.storefront_outlined),
                (3, Icons.person_outline),
              ])
                _NavItem(
                  icon: icon,
                  label: _titles[i],
                  selected: _index == i,
                  onTap: () => setState(() => _index = i),
                ),
            ],
          ),
        ),
      ),
      backgroundColor: colors.backgroundGradient == null ? colors.background : Colors.transparent,
    );
  }

  void _celebrate(AchievementList list) {
    final unlocked = {for (final item in list.items) if (item.unlocked) item.id};
    final seen = _seenAchievements;
    _seenAchievements = unlocked;
    if (seen == null) return;
    final fresh = [
      for (final item in list.items)
        if (item.unlocked && !seen.contains(item.id)) item,
    ];
    if (fresh.isEmpty) return;
    if (fresh.length == 1) {
      final item = fresh.first;
      showMessage(context, 'Başarım: ${item.name}. +${item.rewardCoins} coin');
      return;
    }
    final coins = fresh.fold<int>(0, (sum, item) => sum + item.rewardCoins);
    showMessage(context, 'Başarım: ${fresh.map((item) => item.name).join(', ')}. +$coins coin');
  }
}

const _notchMargin = 8.0;

/// Matches the circular DepthButton docked at the bar's top edge.
const _fabSize = Size(64, 70);

/// Strokes the top edge of the notched bar, following the notch around the add button.
class _BarOutline extends CustomPainter {
  const _BarOutline(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final guest = Rect.fromCenter(
      center: Offset(size.width / 2, 0),
      width: _fabSize.width,
      height: _fabSize.height,
    ).inflate(_notchMargin);
    final host = Rect.fromLTRB(-4, 0, size.width + 4, size.height + 4);
    final path = const CircularNotchedRectangle().getOuterPath(host, guest);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_BarOutline old) => old.color != color;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Tooltip(
          message: label,
            child: DepthButton(
            icon: icon,
            selected: selected,
            semanticLabel: label,
            onPressed: onTap,
          ),
        ),
      ),
    );
  }
}
