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
import '../../transactions/presentation/recurrence_section.dart';
import '../data/fixed_expense_api.dart';
import '../data/fixed_expense_models.dart';

class MissingFixedExpenseScreen extends StatelessWidget {
  const MissingFixedExpenseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Düzenli işlem')),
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
  late String _kind = widget.existing?.kind ?? 'expense';
  late String _frequency = widget.existing?.frequency ?? 'monthly';
  late int _dueDay = widget.existing?.dueDay ?? 1;
  late int _dueMonth = widget.existing?.dueMonth ?? DateTime.now().month;
  late int _dueWeekday = widget.existing?.dueWeekday ?? DateTime.now().weekday;
  late bool _active = widget.existing?.isActive ?? true;
  late bool _autoRecord = widget.existing?.autoRecord ?? false;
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

  List<CategoryItem> get _visible => _categories.where((item) => item.kind == _kind).toList();

  Future<void> _load() async {
    try {
      final rows = await ref.read(transactionApiProvider).categories();
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _categoryId ??= _defaultCategory(rows);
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

  String? _defaultCategory(List<CategoryItem> rows) {
    final visible = rows.where((item) => item.kind == _kind);
    if (_kind == 'expense') {
      return visible.where((item) => item.name == 'Faturalar').firstOrNull?.id ?? visible.firstOrNull?.id;
    }
    return visible.where((item) => item.name == 'Maaş').firstOrNull?.id ?? visible.firstOrNull?.id;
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
            kind: _kind,
            dueDay: _frequency == 'weekly' ? null : _dueDay,
            dueWeekday: _frequency == 'weekly' ? _dueWeekday : null,
            frequency: _frequency,
            dueMonth: _frequency == 'yearly' ? _dueMonth : null,
            isActive: _active,
            autoRecord: _autoRecord,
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
      appBar: AppBar(title: Text(widget.existing == null ? 'Düzenli işlem ekle' : 'Düzenli işlemi düzenle')),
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
                      SegmentedButton<String>(
                        style: SegmentedButton.styleFrom(side: BorderSide(color: colors.textPrimary)),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'expense', label: Text('Gider'), icon: Icon(Icons.arrow_downward_rounded)),
                          ButtonSegment(value: 'income', label: Text('Gelir'), icon: Icon(Icons.arrow_upward_rounded)),
                        ],
                        selected: {_kind},
                        onSelectionChanged: (value) => setState(() {
                          _kind = value.first;
                          if (!_visible.any((item) => item.id == _categoryId)) {
                            _categoryId = _defaultCategory(_categories);
                          }
                        }),
                      ),
                      const SizedBox(height: 16),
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
                          for (final category in _visible)
                            InputChip(
                              avatar: Icon(categoryIcon(category.icon), size: 18, color: category.color),
                              label: Text(category.name),
                              selected: _categoryId == category.id,
                              onPressed: () => setState(() => _categoryId = category.id),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ScheduleFields(
                        value: ScheduleValue(
                          frequency: _frequency,
                          dueDay: _dueDay,
                          dueMonth: _dueMonth,
                          dueWeekday: _dueWeekday,
                        ),
                        onChanged: (value) => setState(() {
                          _frequency = value.frequency;
                          _dueDay = value.dueDay;
                          _dueMonth = value.dueMonth;
                          _dueWeekday = value.dueWeekday;
                        }),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Otomatik kaydet'),
                        subtitle: const Text('Vadesi gelince işlem kendiliğinden yazılır.'),
                        value: _autoRecord,
                        onChanged: (value) => setState(() => _autoRecord = value),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Aktif'),
                        value: _active,
                        onChanged: (value) => setState(() => _active = value),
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
