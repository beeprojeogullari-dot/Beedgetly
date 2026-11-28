import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_empty.dart';
import '../../../core/widgets/app_state.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../data/category_style.dart';
import '../data/transaction_api.dart';
import '../data/transaction_models.dart';
import 'category_editor.dart';
import 'recurrence_section.dart';

class MissingTransactionScreen extends StatelessWidget {
  const MissingTransactionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İşlem')),
      body: const AppEmpty(icon: Icons.receipt_long_outlined, message: 'Bu işlem açılamadı.'),
    );
  }
}

class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({super.key, this.existing});

  final TransactionItem? existing;

  @override
  ConsumerState<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: widget.existing?.amount.toInput());
  late final _note = TextEditingController(text: widget.existing?.note);
  late String _kind = widget.existing?.kind ?? 'expense';
  late DateTime _date = widget.existing?.occurredOn ?? dateOnly(DateTime.now());
  String? _categoryId;
  List<CategoryItem> _categories = [];
  final _recurrenceKey = GlobalKey<RecurrenceSectionState>();
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _categoryError;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.existing?.category.id;
    Future.microtask(_loadCategories);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  List<CategoryItem> get _visible => _categories.where((item) => item.kind == _kind).toList();

  CategoryItem? get _selected => _visible.where((item) => item.id == _categoryId).firstOrNull;

  Future<void> _loadCategories() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref.read(transactionApiProvider).categories();
      if (!mounted) return;
      setState(() {
        _categories = rows;
        _loading = false;
        _categoryId ??= _visible.where((item) => item.isSystem).firstOrNull?.id ?? _visible.firstOrNull?.id;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(error).message;
        _loading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final today = dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(2000),
      lastDate: today,
      helpText: 'İşlem tarihi',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _addCategory() async {
    final result = await showCategoryEditor(context, kind: _kind);
    if (result?.category == null) return;
    setState(() {
      _categories = [..._categories, result!.category!];
      _categoryId = result.category!.id;
      _categoryError = null;
    });
  }

  Future<void> _editCategory(CategoryItem category) async {
    final result = await showCategoryEditor(context, kind: _kind, existing: category);
    if (result == null || !mounted) return;
    setState(() {
      if (result.deleted) {
        _categories = _categories.where((item) => item.id != category.id).toList();
        if (_categoryId == category.id) _categoryId = _visible.firstOrNull?.id;
      } else if (result.category != null) {
        _categories = [
          for (final item in _categories) item.id == category.id ? result.category! : item,
        ];
      }
    });
    notifyTransactionsChanged(ref);
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    if (_categoryId == null) {
      setState(() => _categoryError = 'Bir kategori seç.');
    }
    if (!valid || _categoryId == null) return;
    final amount = Money.tryParseTr(_amount.text)!;
    final note = _note.text.trim();
    setState(() => _saving = true);
    try {
      await ref.read(transactionApiProvider).save(
            id: widget.existing?.id,
            kind: _kind,
            categoryId: _categoryId!,
            amount: amount,
            occurredOn: _date,
            note: note.isEmpty ? null : note,
            recurrence: widget.existing == null ? _recurrenceKey.currentState?.selection.toJson() : null,
          );
      if (!mounted) return;
      notifyTransactionsChanged(ref);
      context.pop(true);
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İşlemi sil'),
        content: const Text('Bu işlem kalıcı olarak silinir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(transactionApiProvider).deleteTransaction(existing.id);
      if (!mounted) return;
      notifyTransactionsChanged(ref);
      context.pop(true);
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'İşlem ekle' : 'İşlemi düzenle'),
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
      ),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? AppErrorView(message: _error!, onRetry: _loadCategories)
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
                          ButtonSegment(
                            value: 'income',
                            label: Text('Gelir'),
                            icon: Icon(Icons.arrow_upward_rounded),
                          ),
                          ButtonSegment(
                            value: 'expense',
                            label: Text('Gider'),
                            icon: Icon(Icons.arrow_downward_rounded),
                          ),
                        ],
                        selected: {_kind},
                        onSelectionChanged: _saving
                            ? null
                            : (value) {
                                setState(() {
                                  _kind = value.first;
                                  final stillVisible = _visible.any((item) => item.id == _categoryId);
                                  if (!stillVisible) _categoryId = _visible.firstOrNull?.id;
                                  _categoryError = null;
                                });
                              },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _amount,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        decoration: const InputDecoration(
                          labelText: 'Tutar',
                          suffixText: '₺',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                        validator: (value) {
                          if ((value ?? '').trim().isEmpty) return 'Tutar gerekli.';
                          final money = Money.tryParseTr(value!);
                          if (money == null) return 'Geçerli bir tutar gir.';
                          if (money.kurus <= 0) return 'Tutar sıfırdan büyük olmalı.';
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
                              onPressed: () => setState(() {
                                _categoryId = category.id;
                                _categoryError = null;
                              }),
                              onDeleted: category.isSystem ? null : () => _editCategory(category),
                              deleteIcon: const Icon(Icons.edit_outlined, size: 18),
                              deleteButtonTooltipMessage: 'Düzenle',
                            ),
                          ActionChip(
                            avatar: Icon(Icons.add, color: colors.primary),
                            label: const Text('Kategori ekle'),
                            onPressed: _addCategory,
                          ),
                        ],
                      ),
                      if (_categoryError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, left: 12),
                          child: Text(_categoryError!, style: TextStyle(color: colors.expense, fontSize: 12)),
                        ),
                      const SizedBox(height: 16),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event_outlined),
                        title: const Text('Tarih'),
                        subtitle: Text(formatDateTr(_date)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _pickDate,
                      ),
                      if (widget.existing == null)
                        RecurrenceSection(
                          key: _recurrenceKey,
                          kind: _kind,
                          categoryName: _selected?.name,
                          categoryIsSystem: _selected?.isSystem ?? false,
                          date: _date,
                        ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _note,
                        maxLength: 280,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Not',
                          prefixIcon: Icon(Icons.notes_outlined),
                        ),
                        validator: (value) {
                          if ((value ?? '').trim().length > 280) return 'Not en fazla 280 karakter olabilir.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      LoadingButton(
                        label: widget.existing == null ? 'Kaydet' : 'Güncelle',
                        loading: _saving,
                        onPressed: _save,
                      ),
                      if (widget.existing != null) ...[
                        const SizedBox(height: 8),
                        TextButton(onPressed: _saving ? null : _delete, child: const Text('İşlemi sil')),
                      ],
                    ],
                  ),
                ),
    );
  }
}
