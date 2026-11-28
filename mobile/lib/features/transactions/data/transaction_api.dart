import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import 'transaction_models.dart';

class TransactionApi {
  TransactionApi(this._dio);

  final Dio _dio;

  Future<List<CategoryItem>> categories({String? kind}) {
    return guardApi(() async {
      final response = await _dio.get<List<dynamic>>(
        '/categories',
        queryParameters: {'kind': ?kind},
      );
      return [
        for (final item in response.data ?? const [])
          CategoryItem.fromJson(Map<String, dynamic>.from(item as Map)),
      ];
    });
  }

  Future<CategoryItem> createCategory({
    required String kind,
    required String name,
    required String icon,
    required String color,
  }) {
    return guardApi(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/categories',
        data: {'kind': kind, 'name': name, 'icon': icon, 'color': color},
      );
      return CategoryItem.fromJson(response.data!);
    });
  }

  Future<CategoryItem> updateCategory({
    required String id,
    required String name,
    required String icon,
    required String color,
  }) {
    return guardApi(() async {
      final response = await _dio.put<Map<String, dynamic>>(
        '/categories/$id',
        data: {'name': name, 'icon': icon, 'color': color},
      );
      return CategoryItem.fromJson(response.data!);
    });
  }

  Future<void> deleteCategory(String id) {
    return guardApi(() async {
      await _dio.delete<void>('/categories/$id');
    });
  }

  Future<TransactionPage> list({
    DateTime? from,
    DateTime? to,
    String? kind,
    String? categoryId,
    int limit = 20,
    String? cursor,
  }) {
    return guardApi(() async {
      final fromText = from == null ? null : formatIsoDate(from);
      final toText = to == null ? null : formatIsoDate(to);
      final response = await _dio.get<Map<String, dynamic>>(
        '/transactions',
        queryParameters: {
          'from': ?fromText,
          'to': ?toText,
          'kind': ?kind,
          'category_id': ?categoryId,
          'limit': limit,
          'cursor': ?cursor,
        },
      );
      return TransactionPage.fromJson(response.data!);
    });
  }

  Future<TransactionItem> save({
    String? id,
    required String kind,
    required String categoryId,
    required Money amount,
    required DateTime occurredOn,
    String? note,
    Map<String, dynamic>? recurrence,
  }) {
    return guardApi(() async {
      final body = {
        'kind': kind,
        'category_id': categoryId,
        'amount': amount.toApi(),
        'occurred_on': formatIsoDate(occurredOn),
        'note': note,
        'recurrence': ?recurrence,
      };
      final response = id == null
          ? await _dio.post<Map<String, dynamic>>('/transactions', data: body)
          : await _dio.put<Map<String, dynamic>>('/transactions/$id', data: body);
      return TransactionItem.fromJson(response.data!);
    });
  }

  Future<void> deleteTransaction(String id) {
    return guardApi(() async {
      await _dio.delete<void>('/transactions/$id');
    });
  }
}

final transactionApiProvider = Provider<TransactionApi>((ref) => TransactionApi(ref.watch(dioProvider)));

class TxRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final txRevisionProvider = NotifierProvider<TxRevision, int>(TxRevision.new);

void notifyTransactionsChanged(WidgetRef ref) {
  ref.read(txRevisionProvider.notifier).bump();
}
