import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/cities.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/auth_scaffold.dart';
import '../../profile/data/profile_models.dart';

/// Profile fields from the spec (no first/last name). Used for setup and editing.
class ProfileForm extends StatefulWidget {
  const ProfileForm({
    super.key,
    required this.onSubmit,
    required this.submitLabel,
    this.initial,
  });

  final UserProfile? initial;
  final String submitLabel;
  final Future<void> Function(UserProfile profile) onSubmit;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final _income = TextEditingController(text: widget.initial?.monthlyIncome.toInput());
  late final _occupation = TextEditingController(text: widget.initial?.occupation);
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _age = TextEditingController(text: widget.initial?.age.toString());
  late final _city = TextEditingController(text: widget.initial?.city);
  late Gender? _gender = widget.initial?.gender;
  late Education? _education = widget.initial?.education;
  bool _saving = false;

  @override
  void dispose() {
    _income.dispose();
    _occupation.dispose();
    _title.dispose();
    _age.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _pickCity() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CityPicker(selected: _city.text),
    );
    if (selected != null) setState(() => _city.text = selected);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final title = _title.text.trim();
    final profile = UserProfile(
      monthlyIncome: Money.tryParseTr(_income.text)!,
      occupation: _occupation.text.trim(),
      gender: _gender!,
      education: _education!,
      title: title.isEmpty ? null : title,
      age: int.parse(_age.text.trim()),
      city: _city.text,
    );
    setState(() => _saving = true);
    try {
      await widget.onSubmit(profile);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _income,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Aylık net gelir',
              suffixText: '₺',
              prefixIcon: Icon(Icons.account_balance_wallet_outlined),
              helperText: 'Tavsiyeler bu tutara oranlanır. Örnek: 45.000 veya 45000,50',
              helperMaxLines: 2,
            ),
            validator: (v) {
              if ((v ?? '').trim().isEmpty) return 'Aylık net gelir gerekli.';
              final money = Money.tryParseTr(v!);
              if (money == null) return 'Geçerli bir tutar gir.';
              if (money.kurus > 99999999999999) return 'Tutar çok büyük.';
              return null;
            },
          ),
          gap,
          _OccupationField(controller: _occupation),
          gap,
          DropdownButtonFormField<Gender>(
            initialValue: _gender,
            decoration: const InputDecoration(
              labelText: 'Cinsiyet',
              prefixIcon: Icon(Icons.person_outline),
            ),
            items: [
              for (final g in Gender.values) DropdownMenuItem(value: g, child: Text(g.label)),
            ],
            onChanged: (g) => setState(() => _gender = g),
            validator: (g) => g == null ? 'Bir seçenek seç.' : null,
          ),
          gap,
          DropdownButtonFormField<Education>(
            initialValue: _education,
            decoration: const InputDecoration(
              labelText: 'Öğrenim durumu',
              prefixIcon: Icon(Icons.school_outlined),
            ),
            items: [
              for (final e in Education.values) DropdownMenuItem(value: e, child: Text(e.label)),
            ],
            onChanged: (e) => setState(() => _education = e),
            validator: (e) => e == null ? 'Öğrenim durumunu seç.' : null,
          ),
          gap,
          TextFormField(
            controller: _title,
            textInputAction: TextInputAction.next,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Unvan (isteğe bağlı)',
              prefixIcon: Icon(Icons.badge_outlined),
              counterText: '',
            ),
          ),
          gap,
          TextFormField(
            controller: _age,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 3,
            decoration: const InputDecoration(
              labelText: 'Yaş',
              prefixIcon: Icon(Icons.cake_outlined),
              counterText: '',
            ),
            validator: (v) {
              final age = int.tryParse((v ?? '').trim());
              if (age == null) return 'Yaşını gir.';
              if (age < 13 || age > 100) return 'Yaş 13 ile 100 arasında olmalı.';
              return null;
            },
          ),
          gap,
          TextFormField(
            controller: _city,
            readOnly: true,
            onTap: _pickCity,
            decoration: const InputDecoration(
              labelText: 'Yaşadığın şehir',
              prefixIcon: Icon(Icons.location_city_outlined),
              suffixIcon: Icon(Icons.expand_more),
            ),
            validator: (v) => cities.contains(v) ? null : 'Şehrini seç.',
          ),
          const SizedBox(height: 24),
          LoadingButton(label: widget.submitLabel, loading: _saving, onPressed: _submit),
        ],
      ),
    );
  }
}

class _OccupationField extends StatefulWidget {
  const _OccupationField({required this.controller});

  final TextEditingController controller;

  @override
  State<_OccupationField> createState() => _OccupationFieldState();
}

class _OccupationFieldState extends State<_OccupationField> {
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      optionsBuilder: (value) {
        final query = lowerTr(value.text.trim());
        if (query.isEmpty) return const Iterable<String>.empty();
        return occupationSuggestions.where((o) => lowerTr(o).contains(query));
      },
      fieldViewBuilder: (context, textController, focusNode, onSubmitted) => TextFormField(
        controller: textController,
        focusNode: focusNode,
        textInputAction: TextInputAction.next,
        textCapitalization: TextCapitalization.words,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Meslek',
          prefixIcon: Icon(Icons.work_outline),
          counterText: '',
        ),
        validator: (v) => (v ?? '').trim().length < 2 ? 'Mesleğini yaz.' : null,
      ),
      optionsViewBuilder: (context, onSelected, options) {
        final colors = context.colors;
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: colors.surfaceAlt,
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 420),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final option in options)
                    ListTile(title: Text(option), onTap: () => onSelected(option)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CityPicker extends StatefulWidget {
  const _CityPicker({required this.selected});

  final String selected;

  @override
  State<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<_CityPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final q = lowerTr(_query.trim());
    final filtered = q.isEmpty ? cities : cities.where((c) => lowerTr(c).contains(q)).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'İl ara',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text('Eşleşen il yok.', style: TextStyle(color: colors.textMuted)),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, i) {
                        final city = filtered[i];
                        final selected = city == widget.selected;
                        return ListTile(
                          title: Text(city),
                          trailing: selected ? Icon(Icons.check, color: colors.primary) : null,
                          onTap: () => Navigator.of(context).pop(city),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
