import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../profile/data/account_api.dart';

final _usernamePattern = RegExp(r'^[a-zçğıöşü0-9_.]{3,20}$');

/// Trims, drops a leading @, and lowercases. İ maps to i without a combining dot.
String normalizeUsername(String? value) {
  var v = (value ?? '').trim();
  if (v.startsWith('@')) v = v.substring(1);
  return v.replaceAll('İ', 'i').toLowerCase();
}

String? validateUsername(String? value) {
  final v = normalizeUsername(value);
  if (v.isEmpty) return 'Kullanıcı adı gerekli.';
  if (v.length < 3 || v.length > 20) return 'Kullanıcı adı 3-20 karakter olmalı.';
  if (!_usernamePattern.hasMatch(v)) {
    return 'Harf, rakam, alt çizgi (_) ve nokta (.) kullanılabilir.';
  }
  return null;
}

enum UsernameCheck { idle, checking, available, taken, failed }

/// Username input that checks availability 500 ms after the user stops typing.
class UsernameField extends ConsumerStatefulWidget {
  const UsernameField({super.key, required this.controller, required this.onCheckChanged});

  final TextEditingController controller;
  final ValueChanged<UsernameCheck> onCheckChanged;

  @override
  ConsumerState<UsernameField> createState() => _UsernameFieldState();
}

class _UsernameFieldState extends ConsumerState<UsernameField> {
  Timer? _debounce;
  UsernameCheck _check = UsernameCheck.idle;
  int _requestId = 0;

  void _setCheck(UsernameCheck check) {
    if (!mounted) return;
    setState(() => _check = check);
    widget.onCheckChanged(check);
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final username = normalizeUsername(value);
    if (validateUsername(username) != null) {
      _setCheck(UsernameCheck.idle);
      return;
    }
    _setCheck(UsernameCheck.checking);
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      final id = ++_requestId;
      try {
        final result = await ref.read(accountApiProvider).usernameAvailable(username);
        if (id != _requestId) return;
        _setCheck(result.available ? UsernameCheck.available : UsernameCheck.taken);
      } on ApiException {
        if (id != _requestId) return;
        _setCheck(UsernameCheck.failed);
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (helper, color, icon) = switch (_check) {
      UsernameCheck.checking => ('Kontrol ediliyor…', colors.textMuted, null),
      UsernameCheck.available => ('Bu kullanıcı adı müsait.', colors.income, Icons.check_circle),
      UsernameCheck.taken => ('Bu kullanıcı adı alınmış.', colors.expense, Icons.cancel),
      UsernameCheck.failed => ('Müsaitlik kontrol edilemedi.', colors.warning, Icons.wifi_off),
      UsernameCheck.idle => ('3-20 karakter: harf, rakam, _ ve .', colors.textMuted, null),
    };

    return TextFormField(
      controller: widget.controller,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.next,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: _onChanged,
      validator: (value) {
        final error = validateUsername(value);
        if (error != null) return error;
        if (_check == UsernameCheck.taken) return 'Bu kullanıcı adı alınmış.';
        return null;
      },
      decoration: InputDecoration(
        labelText: 'Kullanıcı adı',
        prefixIcon: const Icon(Icons.alternate_email),
        helperText: helper,
        helperStyle: TextStyle(color: color),
        suffixIcon: _check == UsernameCheck.checking
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            : (icon == null ? null : Icon(icon, color: color)),
      ),
    );
  }
}
