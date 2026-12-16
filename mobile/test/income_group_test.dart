import 'package:beedgetly/features/progress/domain/income_group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('income groups follow the savings-rate and estimate tables', () {
    expect(resolveIncomeGroup(netIncome: 15000, monthlyFixedExpenses: null)?.group.id, 1);
    expect(resolveIncomeGroup(netIncome: 15000, monthlyFixedExpenses: null)?.isEstimated, isTrue);
    expect(resolveIncomeGroup(netIncome: 30000, monthlyFixedExpenses: null)?.group.id, 2);
    expect(resolveIncomeGroup(netIncome: 40000, monthlyFixedExpenses: null)?.group.id, 3);
    expect(resolveIncomeGroup(netIncome: 300000, monthlyFixedExpenses: null)?.group.id, 6);

    final ten = resolveIncomeGroup(netIncome: 40000, monthlyFixedExpenses: 36000);
    expect(ten?.isEstimated, isFalse);
    expect(ten?.group.id, 4);

    expect(resolveIncomeGroup(netIncome: 20000, monthlyFixedExpenses: 21000)?.group.id, 1);
    expect(resolveIncomeGroup(netIncome: 20000, monthlyFixedExpenses: 20000)?.group.id, 1);
    expect(resolveIncomeGroup(netIncome: 100000, monthlyFixedExpenses: 75000)?.group.id, 6);
    expect(resolveIncomeGroup(netIncome: 100000, monthlyFixedExpenses: 85100)?.group.id, 4);
    expect(resolveIncomeGroup(netIncome: 0, monthlyFixedExpenses: null), isNull);
    expect(resolveIncomeGroup(netIncome: null, monthlyFixedExpenses: 1000), isNull);
  });
}
