import 'package:intl/intl.dart';

final _tryFormat = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2);

/// Tutarlar kuruş cinsinden tamsayı. 1 ₺ = 100 kuruş.
class Money {
  const Money._(this.kurus);

  final int kurus;

  factory Money.fromKurus(int kurus) => Money._(kurus);

  /// API'den gelen `"45000.50"` biçimini okur.
  factory Money.fromApi(Object value) {
    final text = value.toString();
    final negative = text.startsWith('-');
    final parts = (negative ? text.substring(1) : text).split('.');
    final whole = int.parse(parts[0]);
    final frac = parts.length > 1 ? int.parse(parts[1].padRight(2, '0').substring(0, 2)) : 0;
    final kurus = whole * 100 + frac;
    return Money._(negative ? -kurus : kurus);
  }

  /// Kullanıcı girdisini okur: `45.000,50`, `45000,5`, `45000`. Geçersizse null.
  static Money? tryParseTr(String input) {
    final text = input.trim().replaceAll(' ', '').replaceAll('₺', '');
    if (!RegExp(r'^\d{1,3}(\.\d{3})*(,\d{1,2})?$|^\d+(,\d{1,2})?$').hasMatch(text)) {
      return null;
    }
    final parts = text.replaceAll('.', '').split(',');
    final whole = int.parse(parts[0]);
    final frac = parts.length > 1 ? int.parse(parts[1].padRight(2, '0')) : 0;
    return Money._(whole * 100 + frac);
  }

  Money operator +(Money other) => Money._(kurus + other.kurus);

  Money operator -(Money other) => Money._(kurus - other.kurus);

  /// API'ye gönderilen biçim: `"45000.50"`.
  String toApi() {
    final sign = kurus < 0 ? '-' : '';
    final abs = kurus.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  /// Form alanında düzenleme için: `45000,50`.
  String toInput() {
    final abs = kurus.abs();
    final frac = abs % 100;
    return frac == 0 ? '${abs ~/ 100}' : '${abs ~/ 100},${frac.toString().padLeft(2, '0')}';
  }

  String format() => _tryFormat.format(kurus / 100);

  @override
  bool operator ==(Object other) => other is Money && other.kurus == kurus;

  @override
  int get hashCode => kurus.hashCode;

  @override
  String toString() => toApi();
}
