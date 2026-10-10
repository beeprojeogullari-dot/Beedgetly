import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../progress/data/progress_api.dart';
import '../../transactions/data/category_style.dart';
import '../../transactions/data/transaction_api.dart';
import '../../transactions/data/transaction_models.dart';
import '../data/fixed_expense_api.dart';
import '../data/fixed_expense_models.dart';

class MissingFixedExpenseScreen extends StatelessWidget {
  const MissingFixedExpenseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sabit gider')),
      body: const AppEmpty(icon: Icons.event_repeat_outlined, message: 'Bu kalem açılamadı.'),
    );
  }
}

class FixedExpenseFormScreen extends ConsumerStatefulWidget {
  const FixedExpenseFormScreen({super.key, this.existing});

  final FixedExpenseItem? existing;

  @override
  ConsumerState<FixedExpenseFormScreen> createState() => _FixedExpenseFormScreenState();
}

class _FixedExpenseFormScreenState extends ConsumerState<FixedExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _amount = TextEditingController(text: widget.existing?.amount.toInput());
  late String _frequency = widget.existing?.frequency ?? 'monthly';
  late int _dueDay = widget.existing?.dueDay ?? 1;
  late int _dueMonth = widget.existing?.dueMonth ?? DateTime.now().month;
  late bool _active = widget.existing?.isActive ?? true;
  String? _categoryId;
  List<CategoryItem> _categories = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.existing?.category.id;
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await ref.read(transactionApiProvider).categories(kind: 'expense');
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _categoryId ??= rows.where((item) => item.name == 'Faturalar').firstOrNull?.id ?? rows.firstOrNull?.id;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _categoryId == null) return;
    final amount = Money.tryParseTr(_amount.text);
    if (amount == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(fixedExpenseApiProvider).save(
            id: widget.existing?.id,
            name: _name.text.trim(),
            amount: amount,
            categoryId: _categoryId!,
            dueDay: _dueDay,
            frequency: _frequency,
            dueMonth: _frequency == 'yearly' ? _dueMonth : null,
            isActive: _active,
          );
      if (!mounted) return;
      if (widget.existing == null) notifyProgressChanged(ref);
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
      appBar: AppBar(title: Text(widget.existing == null ? 'Sabit gider ekle' : 'Sabit gideri düzenle')),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? AppErrorView(message: _error!, onRetry: _load)
              : Form(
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
                          if (text.isEmpty || text.length > 80) return 'Ad 1-80 karakter olmalı.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        decoration: const InputDecoration(labelText: 'Tutar', suffixText: '₺'),
                        validator: (value) {
                          final money = Money.tryParseTr(value ?? '');
                          if (money == null || money.kurus <= 0) return 'Geçerli bir tutar gir.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      Text('Kategori', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final category in _categories)
                            InputChip(
                              avatar: Icon(categoryIcon(category.icon), size: 18, color: category.color),
                              label: Text(category.name),
                              selected: _categoryId == category.id,
                              onPressed: () => setState(() => _categoryId = category.id),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'monthly', label: Text('Aylık')),
                          ButtonSegment(value: 'yearly', label: Text('Yıllık')),
                        ],
                        selected: {_frequency},
                        onSelectionChanged: (value) => setState(() => _frequency = value.first),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int>(
                        initialValue: _dueDay,
                        decoration: const InputDecoration(labelText: 'Ödeme günü'),
                        items: [
                          for (var day = 1; day <= 31; day++)
                            DropdownMenuItem(value: day, child: Text('$day')),
                        ],
                        onChanged: (value) => setState(() => _dueDay = value ?? _dueDay),
                      ),
                      if (_frequency == 'yearly') ...[
                        const SizedBox(height: 16),
                        DropdownButtonFormField<int>(
                          initialValue: _dueMonth,
                          decoration: const InputDecoration(labelText: 'Ödeme ayı'),
                          items: [
                            for (var month = 1; month <= 12; month++)
                              DropdownMenuItem(value: month, child: Text(turkishMonths[month - 1])),
                          ],
                          onChanged: (value) => setState(() => _dueMonth = value ?? _dueMonth),
                        ),
                      ],
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Aktif'),
                        value: _active,
                        onChanged: (value) => setState(() => _active = value),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '31. gün, o ay yoksa ayın son gününe kayar.',
                        style: TextStyle(color: colors.textMuted, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
                      LoadingButton(
                        label: widget.existing == null ? 'Kaydet' : 'Güncelle',
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
    );
  }
}
