import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../transactions/data/category_style.dart';
import '../data/habit_api.dart';

class HabitTypeFormScreen extends ConsumerStatefulWidget {
  const HabitTypeFormScreen({super.key});

  @override
  ConsumerState<HabitTypeFormScreen> createState() => _HabitTypeFormScreenState();
}

class _HabitTypeFormScreenState extends ConsumerState<HabitTypeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _unit = TextEditingController();
  final _cost = TextEditingController();
  String _icon = 'category';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final costText = _cost.text.trim();
    final cost = costText.isEmpty ? null : Money.tryParseTr(costText);
    if (costText.isNotEmpty && cost == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(habitApiProvider).createType(
            name: _name.text.trim(),
            icon: _icon,
            unitLabel: _unit.text.trim(),
            defaultUnitCost: cost,
          );
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      showMessage(context, ApiException.from(error).message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Tür ekle')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Ad', prefixIcon: Icon(Icons.badge_outlined)),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty || text.length > 40) return 'Ad 1-40 karakter olmalı.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _unit,
              decoration: const InputDecoration(labelText: 'Birim', prefixIcon: Icon(Icons.straighten)),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty || text.length > 20) return 'Birim 1-20 karakter olmalı.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: const InputDecoration(labelText: 'Varsayılan birim maliyet', suffixText: '₺'),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return null;
                if (Money.tryParseTr(text) == null) return 'Geçerli bir tutar gir.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            Text('Simge', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final key in categoryIconKeys)
                  IconButton(
                    tooltip: 'Simge',
                    onPressed: () => setState(() => _icon = key),
                    style: IconButton.styleFrom(
                      backgroundColor: _icon == key ? colors.primary.withValues(alpha: 0.18) : colors.surfaceAlt,
                      minimumSize: const Size(48, 48),
                    ),
                    icon: Icon(categoryIcon(key), color: _icon == key ? colors.primary : colors.textMuted),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            LoadingButton(label: 'Kaydet', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
