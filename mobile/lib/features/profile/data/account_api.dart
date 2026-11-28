import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import 'profile_models.dart';

class AccountApi {
  const AccountApi(this._dio);

  final Dio _dio;

  Future<UsernameAvailability> usernameAvailable(String username) => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/auth/username-available',
          queryParameters: {'u': username},
        );
        return UsernameAvailability.fromJson(res.data!);
      });

  /// Only called after the required consents and the privacy notice were accepted on screen.
  Future<Me> register(String username, {required bool commercialMessages}) => guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/register',
          data: {
            'username': username,
            'accepted_privacy_notice': true,
            'accepted_explicit_consent': true,
            'accepted_terms': true,
            'commercial_messages': commercialMessages,
          },
        );
        return Me.fromJson(res.data!);
      });

  Future<Me> me() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/me');
        return Me.fromJson(res.data!);
      });

  Future<void> deleteMe() => guardApi(() => _dio.delete<void>('/me'));

  Future<UserProfile> profile() => guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>('/me/profile');
        return UserProfile.fromJson(res.data!);
      });

  Future<UserProfile> saveProfile(UserProfile profile) => guardApi(() async {
        final res = await _dio.put<Map<String, dynamic>>('/me/profile', data: profile.toJson());
        return UserProfile.fromJson(res.data!);
      });
}

final accountApiProvider = Provider<AccountApi>((ref) => AccountApi(ref.watch(dioProvider)));
