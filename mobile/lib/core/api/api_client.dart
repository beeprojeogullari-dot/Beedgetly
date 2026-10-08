import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_interceptor.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000/api/v1',
);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.add(AuthInterceptor());
  return dio;
});

class ApiException implements Exception {
  const ApiException({required this.code, required this.message, this.status});

  final int? status;
  final String code;
  final String message;

  static const network = ApiException(
    code: 'network',
    message: 'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.',
  );

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['code'] is String && data['message'] is String) {
        return ApiException(
          status: error.response?.statusCode,
          code: data['code'] as String,
          message: data['message'] as String,
        );
      }
      if (error.response == null) return network;
      return ApiException(
        status: error.response?.statusCode,
        code: 'error',
        message: 'Beklenmeyen bir hata oluştu.',
      );
    }
    return const ApiException(code: 'error', message: 'Beklenmeyen bir hata oluştu.');
  }

  @override
  String toString() => message;
}

/// Runs [request] and converts any failure into an [ApiException].
Future<T> guardApi<T>(Future<T> Function() request) async {
  try {
    return await request();
  } catch (e) {
    throw ApiException.from(e);
  }
}
