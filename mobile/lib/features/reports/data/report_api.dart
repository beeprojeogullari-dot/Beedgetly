import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/dates.dart';
import 'report_models.dart';
import 'report_period.dart';

class ReportApi {
  ReportApi(this._dio);

  final Dio _dio;

  Future<ReportSummary> summary({required ReportPeriod period, required DateTime anchor}) {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/reports/summary',
        queryParameters: {
          'period': period.apiValue,
          'anchor': formatIsoDate(dateOnly(anchor)),
        },
      );
      return ReportSummary.fromJson(response.data!);
    });
  }

  Future<MarketSnapshot> indicators() {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>('/reports/indicators');
      return MarketSnapshot.fromJson(response.data!);
    });
  }

  Future<InvestmentReturns> investments() {
    return guardApi(() async {
      final response = await _dio.get<Map<String, dynamic>>('/reports/investments');
      return InvestmentReturns.fromJson(response.data!);
    });
  }
}

final reportApiProvider = Provider<ReportApi>((ref) => ReportApi(ref.watch(dioProvider)));
