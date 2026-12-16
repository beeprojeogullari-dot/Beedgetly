class IncomeGroup {
  const IncomeGroup({
    required this.id,
    required this.name,
    required this.ses,
    required this.incomeMin,
    required this.incomeMax,
    required this.populationPercent,
  });

  final int id;
  final String name;
  final String ses;
  final double incomeMin;
  final double? incomeMax;
  final double populationPercent;

  String get populationLabel => '~%${populationPercent.toStringAsFixed(0)}';
}

const incomeGroups = [
  IncomeGroup(id: 1, name: 'Grup 1: Kırılgan / Eşik Altı', ses: 'E', incomeMin: 0, incomeMax: 22000, populationPercent: 10),
  IncomeGroup(id: 2, name: 'Grup 2: Asgari Ücret Bandı', ses: 'D', incomeMin: 22000, incomeMax: 32000, populationPercent: 14),
  IncomeGroup(id: 3, name: 'Grup 3: Alt-Orta / Geçim Sınırı', ses: 'C2', incomeMin: 32000, incomeMax: 56000, populationPercent: 32),
  IncomeGroup(id: 4, name: 'Grup 4: Orta / Dengeli Bütçe', ses: 'C1 (Alt)', incomeMin: 56000, incomeMax: 95000, populationPercent: 22),
  IncomeGroup(id: 5, name: 'Grup 5: Üst-Orta / Büyüme Odaklı', ses: 'C1 (Üst) / B (Alt)', incomeMin: 95000, incomeMax: 160000, populationPercent: 12),
  IncomeGroup(id: 6, name: 'Grup 6: Nitelikli Varlık Biriktiren', ses: 'B (Üst)', incomeMin: 160000, incomeMax: null, populationPercent: 6),
];

class IncomeGroupResult {
  const IncomeGroupResult({required this.group, required this.isEstimated, this.savingsRate});

  final IncomeGroup group;
  final bool isEstimated;
  final double? savingsRate;
}

/// [monthlyFixedExpenses] is null when the user has no active fixed expenses.
/// A non-positive [netIncome] means the income is missing.
IncomeGroupResult? resolveIncomeGroup({required double? netIncome, required double? monthlyFixedExpenses}) {
  if (netIncome == null || netIncome <= 0) return null;
  if (monthlyFixedExpenses == null) {
    return IncomeGroupResult(group: _byIncome(netIncome), isEstimated: true);
  }
  final rate = (netIncome - monthlyFixedExpenses) / netIncome;
  return IncomeGroupResult(group: _byRate(rate), isEstimated: false, savingsRate: rate);
}

IncomeGroup _byIncome(double income) {
  for (final group in incomeGroups) {
    final max = group.incomeMax;
    if (income >= group.incomeMin && (max == null || income < max)) return group;
  }
  return incomeGroups.last;
}

IncomeGroup _byRate(double rate) {
  if (rate <= 0) return incomeGroups[0];
  if (rate < 0.03) return incomeGroups[1];
  if (rate < 0.08) return incomeGroups[2];
  if (rate < 0.15) return incomeGroups[3];
  if (rate < 0.25) return incomeGroups[4];
  return incomeGroups[5];
}
