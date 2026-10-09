import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty.dart';
import '../../auth/data/session_controller.dart';
import '../../profile/presentation/profile_tab.dart';
import '../../reports/presentation/reports_tab.dart';
import '../../streak/presentation/streak_prompt.dart';
import 'home_tab.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  static const _titles = ['Ana Sayfa', 'Raporlar', 'Pazar', 'Profil'];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) recordDailyCheckIn(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final session = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => TextButton(
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48))),
              onPressed: session.me == null ? null : () => context.push('/coins'),
              child: Text(
                '${session.me?.coins ?? 0} ${AppStrings.currencyName}',
                style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          const HomeTab(),
          ReportsTab(active: _index == 1),
          const AppEmpty(icon: Icons.storefront_outlined, message: 'Pazar yakında açılıyor.'),
          const ProfileTab(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        tooltip: 'İşlem ekle',
        elevation: 6,
        onPressed: () => context.push('/transactions/new'),
        child: const Icon(Icons.add, size: 30),
      ),
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        padding: EdgeInsets.zero,
        height: 72,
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
      backgroundColor: colors.background,
    );
  }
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
    final colors = context.colors;
    final color = selected ? colors.primary : colors.textMuted;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(color: color, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
