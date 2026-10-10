import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import 'market_models.dart';

class MarketApi {
  const MarketApi(this._dio);

  final Dio _dio;

  Future<List<MarketItem>> items({String? type}) => guardApi(() async {
        final response = await _dio.get<List<dynamic>>(
          '/market/items',
          queryParameters: {'type': ?type},
        );
        return [
          for (final row in response.data ?? const [])
            MarketItem.fromJson(row as Map<String, dynamic>),
        ];
      });

  Future<PurchaseResult> purchase(String id) => guardApi(() async {
        final response = await _dio.post<Map<String, dynamic>>('/market/items/$id/purchase');
        return PurchaseResult.fromJson(response.data!);
      });

  Future<Inventory> inventory() => guardApi(() async {
        final response = await _dio.get<Map<String, dynamic>>('/inventory');
        return Inventory.fromJson(response.data!);
      });

  Future<Inventory> equip({required String slot, required String itemId}) => guardApi(() async {
        final response = await _dio.put<Map<String, dynamic>>(
          '/inventory/equip',
          data: {'slot': slot, 'item_id': itemId},
        );
        return Inventory.fromJson(response.data!);
      });
}

final marketApiProvider = Provider<MarketApi>((ref) => MarketApi(ref.watch(dioProvider)));

final inventoryProvider = FutureProvider<Inventory>((ref) => ref.watch(marketApiProvider).inventory());
