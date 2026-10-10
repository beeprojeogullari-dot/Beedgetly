import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import 'progress_models.dart';

class ProgressApi {
  const ProgressApi(this._dio);

  final Dio _dio;

  Future<AchievementList> achievements() => guardApi(() async {
        final response = await _dio.get<Map<String, dynamic>>('/achievements');
        return AchievementList.fromJson(response.data!);
      });

  Future<MilestoneList> milestones() => guardApi(() async {
        final response = await _dio.get<Map<String, dynamic>>('/milestones');
        return MilestoneList.fromJson(response.data!);
      });

  Future<UnlockResult> unlock(String id) => guardApi(() async {
        final response = await _dio.post<Map<String, dynamic>>('/milestones/$id/unlock');
        return UnlockResult.fromJson(response.data!);
      });

  Future<AdviceList> advice() => guardApi(() async {
        final response = await _dio.get<Map<String, dynamic>>('/advice');
        return AdviceList.fromJson(response.data!);
      });
}

final progressApiProvider = Provider<ProgressApi>((ref) => ProgressApi(ref.watch(dioProvider)));

final achievementsProvider = FutureProvider<AchievementList>(
  (ref) => ref.watch(progressApiProvider).achievements(),
);

final adviceProvider = FutureProvider<AdviceList>((ref) => ref.watch(progressApiProvider).advice());

void notifyProgressChanged(WidgetRef ref) {
  ref.invalidate(achievementsProvider);
  ref.invalidate(adviceProvider);
}
