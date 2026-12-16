import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import 'habit_models.dart';

class HabitLogPage {
  const HabitLogPage({required this.items, this.nextCursor});

  final List<HabitLogItem> items;
  final String? nextCursor;
}

class HabitApi {
  HabitApi(this._dio);

  final Dio _dio;

  Future<List<HabitTypeItem>> types() {
    return guardApi(() async {
      final response = await _dio.get<List<dynamic>>('/habits/types');
      return [
        for (final item in response.data ?? const [])
          HabitTypeItem.fromJson(Map<String, dynamic>.from(item as Map)),
      ];
    });
  }

  Future<HabitTypeItem> createType({
    required String name,
    required String icon,
    required String unitLabel,
    Money? defaultUnitCost,
  }) {
    return guardApi(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/habits/types',
        data: {
          'name': name,
          'icon': icon,
          'unit_label': unitLabel,
          'default_unit_cost': defaultUnitCost?.toApi(),
        },
      );
      return HabitTypeItem.fromJson(response.data!);
    });
  }

  Future<HabitLogPage> logs({DateTime? from, DateTime? to, String? cursor}) {
    return guardApi(() async {
      final fromText = from == null ? null : formatIsoDate(from);
      final toText = to == null ? null : formatIsoDate(to);
      final response = await _dio.get<Map<String, dynamic>>(
        '/habits/logs',
        queryParameters: {
          'from': ?fromText,
          'to': ?toText,
          'cursor': ?cursor,
          'limit': 100,
        },
      );
      final items = response.data?['items'] as List? ?? const [];
      return HabitLogPage(
        items: [
          for (final item in items) HabitLogItem.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
        nextCursor: response.data?['next_cursor'] as String?,
      );
    });
  }

  Future<HabitLogItem> saveLog({
    String? id,
    required String habitTypeId,
    required DateTime occurredOn,
    required String quantity,
    required Money unitCost,
  }) {
    return guardApi(() async {
      final body = {
        'habit_type_id': habitTypeId,
        'occurred_on': formatIsoDate(occurredOn),
        'quantity': quantity,
        'unit_cost': unitCost.toApi(),
      };
      final response = id == null
          ? await _dio.post<Map<String, dynamic>>('/habits/logs', data: body)
          : await _dio.put<Map<String, dynamic>>('/habits/logs/$id', data: body);
      return HabitLogItem.fromJson(response.data!);
    });
  }

  Future<void> deleteLog(String id) {
    return guardApi(() async {
      await _dio.delete<void>('/habits/logs/$id');
    });
  }

  Future<HabitSummary> summary({required HabitChartPeriod period, required DateTime anchor}) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/habits/summary',
        queryParameters: {
          'period': period.apiValue,
          'anchor': formatIsoDate(anchor),
        },
      );
      return HabitSummary.fromJson(response.data!);
    });
  }
}

final habitApiProvider = Provider<HabitApi>((ref) => HabitApi(ref.watch(dioProvider)));
