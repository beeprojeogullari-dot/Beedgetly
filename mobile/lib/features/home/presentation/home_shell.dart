import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../profile/presentation/profile_tab.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _titles = ['Ana Sayfa', 'Raporlar', 'Pazar', 'Profil'];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: IndexedStack(
        index: _index,
        children: const [
          AppEmpty(icon: Icons.home_outlined, message: 'Özetin burada görünecek.'),
          AppEmpty(icon: Icons.bar_chart_outlined, message: 'Raporların burada görünecek.'),
          AppEmpty(icon: Icons.storefront_outlined, message: 'Pazar yakında açılıyor.'),
          ProfileTab(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        tooltip: 'İşlem ekle',
        elevation: 6,
        onPressed: () => showMessage(context, 'İşlem ekleme bir sonraki aşamada geliyor.'),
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
