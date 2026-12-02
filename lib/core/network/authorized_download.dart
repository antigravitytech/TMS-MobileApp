import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_response.dart';
import 'dio_exception_handler.dart';
import 'dio_repository.dart';

/// Fetches a file that needs the signed-in user's token, such as an export
/// or a printable poster, as bytes.
final authorizedDownloadProvider = Provider<AuthorizedDownload>(
  (ref) => DioAuthorizedDownload(ref.watch(dioRepositoryProvider)),
);

abstract class AuthorizedDownload {
  Future<ApiResponse<Uint8List>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  });
}

class DioAuthorizedDownload implements AuthorizedDownload {
  const DioAuthorizedDownload(this._dio);
  final DioRepository _dio;

  @override
  Future<ApiResponse<Uint8List>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: queryParameters,
        withToken: true,
        responseType: ResponseType.bytes,
      );
      final data = response.data;
      return ApiResponse.success(
        data == null ? null : Uint8List.fromList(data),
        statusCode: response.statusCode,
      );
    } catch (error) {
      return DioExceptionHandler.handleDioException<Uint8List>(error);
    }
  }
}
