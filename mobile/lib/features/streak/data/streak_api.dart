import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/dates.dart';
import 'streak_models.dart';

class StreakApi {
  StreakApi(this._dio);

  final Dio _dio;

  Future<StreakSnapshot> checkIn() {
    return guardApi(() async {
      final response = await _dio.post<Map<String, dynamic>>('/streak/check-in');
      return StreakSnapshot.fromJson(response.data!);
    });
  }

  Future<StreakSnapshot> current() {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>('/streak');
      return StreakSnapshot.fromJson(response.data!);
    });
  }

  Future<List<DateTime>> calendar(String month) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/streak/calendar',
        queryParameters: {'month': month},
      );
      final dates = response.data?['dates'] as List? ?? const [];
      return [for (final item in dates) parseIsoDate(item as String)];
    });
  }

  Future<LedgerPage> ledger({String? cursor}) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/coins/ledger',
        queryParameters: {
          'limit': 50,
          'cursor': ?cursor,
        },
      );
      return LedgerPage.fromJson(response.data!);
    });
  }
}

final streakApiProvider = Provider<StreakApi>((ref) => StreakApi(ref.watch(dioProvider)));
