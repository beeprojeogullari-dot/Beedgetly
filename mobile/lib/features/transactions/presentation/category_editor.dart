import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../data/category_style.dart';
import '../data/transaction_api.dart';
import '../data/transaction_models.dart';

class CategoryEditorResult {
  const CategoryEditorResult.saved(this.category) : deleted = false;
  const CategoryEditorResult.deleted() : category = null, deleted = true;

  final CategoryItem? category;
  final bool deleted;
}

Future<CategoryEditorResult?> showCategoryEditor(
  BuildContext context, {
  required String kind,
  CategoryItem? existing,
}) {
  return showModalBottomSheet<CategoryEditorResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => CategoryEditorSheet(kind: kind, existing: existing),
  );
}

class CategoryEditorSheet extends ConsumerStatefulWidget {
  const CategoryEditorSheet({super.key, required this.kind, this.existing});

  final String kind;
  final CategoryItem? existing;

  @override
  ConsumerState<CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<CategoryEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late String _icon = widget.existing?.icon ?? 'category';
  late String _color = widget.existing?.colorHex ?? '';
  bool _saving = false;
  bool _pickedDefaultColor = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_color.isNotEmpty || _pickedDefaultColor) return;
    _color = colorToHex(context.colors.primary);
    _pickedDefaultColor = true;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_color.isEmpty) {
      showMessage(context, 'Bir renk seç.');
      return;
    }
    setState(() => _saving = true);
    try {
      final api = ref.read(transactionApiProvider);
      final existing = widget.existing;
      final category = existing == null
          ? await api.createCategory(kind: widget.kind, name: _name.text.trim(), icon: _icon, color: _color)
          : await api.updateCategory(id: existing.id, name: _name.text.trim(), icon: _icon, color: _color);
      if (mounted) Navigator.pop(context, CategoryEditorResult.saved(category));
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
        title: const Text('Kategoriyi sil'),
        content: const Text('Bu kategorideki işlemler Diğer kategorisine taşınır.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(transactionApiProvider).deleteCategory(existing.id);
      if (mounted) Navigator.pop(context, const CategoryEditorResult.deleted());
    } on ApiException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = categoryColorChoices(
      income: colors.income,
      expense: colors.expense,
      warning: colors.warning,
      primary: colors.primary,
      primaryDim: colors.primaryDim,
      muted: colors.textMuted,
    );
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'Kategori ekle' : 'Kategoriyi düzenle',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(labelText: 'Ad', prefixIcon: Icon(Icons.label_outline)),
                validator: (value) {
                  final name = (value ?? '').trim();
                  if (name.isEmpty) return 'Kategori adı gerekli.';
                  if (name.length > 40) return 'Kategori adı en fazla 40 karakter olabilir.';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Text('İkon', style: TextStyle(color: colors.textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final key in categoryIconKeys)
                    _IconChoice(
                      selected: _icon == key,
                      icon: categoryIcon(key),
                      onTap: () => setState(() => _icon = key),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Renk', style: TextStyle(color: colors.textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final color in palette)
                    _ColorChoice(
                      color: color,
                      selected: _color == colorToHex(color),
                      onTap: () => setState(() => _color = colorToHex(color)),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              LoadingButton(label: 'Kaydet', loading: _saving, onPressed: _save),
              if (widget.existing != null) ...[
                const SizedBox(height: 8),
                TextButton(onPressed: _saving ? null : _delete, child: const Text('Kategoriyi sil')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({required this.selected, required this.icon, required this.onTap});

  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? colors.primary : colors.border),
        ),
        child: Icon(icon, color: selected ? colors.onPrimary : colors.textPrimary),
      ),
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({required this.color, required this.selected, required this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: context.colors.textPrimary, width: selected ? 2 : 0),
          ),
        ),
      ),
    );
  }
}
