import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/money.dart';
import 'fixed_expense_models.dart';

class FixedExpenseApi {
  FixedExpenseApi(this._dio);

  final Dio _dio;

  Future<FixedExpenseList> list() {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>('/fixed-expenses');
      return FixedExpenseList.fromJson(response.data!);
    });
  }

  Future<FixedExpenseItem> save({
    String? id,
    required String name,
    required Money amount,
    required String categoryId,
    required String kind,
    int? dueDay,
    int? dueWeekday,
    required String frequency,
    int? dueMonth,
    required bool isActive,
    required bool autoRecord,
  }) {
    return guardApi(() async {
      final body = {
        'name': name,
        'amount': amount.toApi(),
        'category_id': categoryId,
        'kind': kind,
        'due_day': dueDay,
        'due_weekday': dueWeekday,
        'frequency': frequency,
        'due_month': dueMonth,
        'is_active': isActive,
        'auto_record': autoRecord,
      };
      final response = id == null
          ? await _dio.post<Map<String, dynamic>>('/fixed-expenses', data: body)
          : await _dio.put<Map<String, dynamic>>('/fixed-expenses/$id', data: body);
      return FixedExpenseItem.fromJson(response.data!);
    });
  }

  Future<void> delete(String id) {
    return guardApi(() async {
      await _dio.delete<void>('/fixed-expenses/$id');
    });
  }

  Future<FixedExpenseItem> pay(String id, String period) {
    return guardApi(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/fixed-expenses/$id/pay',
        queryParameters: {'period': period},
      );
      return FixedExpenseItem.fromJson(response.data!);
    });
  }
}

final fixedExpenseApiProvider = Provider<FixedExpenseApi>((ref) => FixedExpenseApi(ref.watch(dioProvider)));
