/// Tutarlar kuruş cinsinden tamsayı. 1 ₺ = 100 kuruş.
class Money {
  const Money._(this.kurus);

  final int kurus;

  factory Money.fromKurus(int kurus) => Money._(kurus);

  factory Money.fromTry(num amount) {
    return Money._((amount * 100).round());
  }

  double get asTry => kurus / 100.0;

  Money operator +(Money other) => Money._(kurus + other.kurus);

  Money operator -(Money other) => Money._(kurus - other.kurus);

  @override
  String toString() => asTry.toStringAsFixed(2);
}
