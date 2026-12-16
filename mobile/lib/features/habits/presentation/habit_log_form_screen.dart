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
import '../../progress/data/progress_api.dart';
import '../../transactions/data/category_style.dart';
import '../data/habit_api.dart';
import '../data/habit_models.dart';

class MissingHabitLogScreen extends StatelessWidget {
  const MissingHabitLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt')),
      body: const AppEmpty(icon: Icons.edit_note_outlined, message: 'Bu kayıt açılamadı.'),
    );
  }
}

class HabitLogFormScreen extends ConsumerStatefulWidget {
  const HabitLogFormScreen({super.key, this.existing});

  final HabitLogItem? existing;

  @override
  ConsumerState<HabitLogFormScreen> createState() => _HabitLogFormScreenState();
}

class _HabitLogFormScreenState extends ConsumerState<HabitLogFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _quantity = TextEditingController(text: widget.existing?.quantity);
  late final _unitCost = TextEditingController(text: widget.existing?.unitCost.toInput());
  late DateTime _date = widget.existing?.occurredOn ?? dateOnly(DateTime.now());
  List<HabitTypeItem> _types = [];
  String? _typeId;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _typeId = widget.existing?.habitType.id;
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _quantity.dispose();
    _unitCost.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final types = await ref.read(habitApiProvider).types();
      if (!mounted) return;
      setState(() {
        _types = types;
        _typeId ??= types.firstOrNull?.id;
        if (widget.existing == null && _unitCost.text.isEmpty) {
          final selected = types.where((type) => type.id == _typeId).firstOrNull;
          final cost = selected?.defaultUnitCost;
          if (cost != null) _unitCost.text = cost.toInput();
        }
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

  void _selectType(HabitTypeItem type) {
    setState(() {
      _typeId = type.id;
      final cost = type.defaultUnitCost;
      if (cost != null && widget.existing == null) _unitCost.text = cost.toInput();
    });
  }

  Future<void> _pickDate() async {
    final today = dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(2000),
      lastDate: today,
      helpText: 'Tarih',
      cancelText: 'Vazgeç',
      confirmText: 'Seç',
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _typeId == null) return;
    final quantity = tryParseQuantity(_quantity.text);
    final unitCost = Money.tryParseTr(_unitCost.text);
    if (quantity == null || unitCost == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(habitApiProvider).saveLog(
            id: widget.existing?.id,
            habitTypeId: _typeId!,
            occurredOn: _date,
            quantity: quantityToApi(quantity),
            unitCost: unitCost,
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

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kaydı sil'),
        content: const Text('Bu kayıt silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(habitApiProvider).deleteLog(existing.id);
      if (!mounted) return;
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      showMessage(context, ApiException.from(error).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Kayıt ekle' : 'Kaydı düzenle'),
        actions: [
          if (widget.existing != null)
            IconButton(tooltip: 'Sil', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? AppErrorView(message: _error!, onRetry: _load)
              : _types.isEmpty
                  ? const AppEmpty(icon: Icons.category_outlined, message: 'Önce bir tür ekle.')
                  : Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        children: [
                          Text(
                            'Bu kayıt günlük, haftalık ve aylık takibe birlikte yansır.',
                            style: TextStyle(color: colors.textMuted),
                          ),
                          const SizedBox(height: 16),
                          Text('Tür', style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final type in _types)
                                InputChip(
                                  avatar: Icon(categoryIcon(type.icon), size: 18, color: colors.primary),
                                  label: Text(type.name),
                                  selected: _typeId == type.id,
                                  onPressed: () => _selectType(type),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.event_outlined),
                            title: const Text('Tarih'),
                            subtitle: Text(formatDateTr(_date)),
                            onTap: _pickDate,
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _quantity,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                            decoration: InputDecoration(
                              labelText: 'Miktar',
                              suffixText: _types.where((type) => type.id == _typeId).firstOrNull?.unitLabel,
                            ),
                            validator: (value) => tryParseQuantity(value ?? '') == null ? 'Geçerli bir miktar gir.' : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _unitCost,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                            decoration: const InputDecoration(labelText: 'Birim maliyet', suffixText: '₺'),
                            validator: (value) {
                              final money = Money.tryParseTr(value ?? '');
                              if (money == null) return 'Geçerli bir tutar gir.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 24),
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
