import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.errors = const {},
  });

  final String message;
  final int? statusCode;
  final Map<String, List<String>> errors;

  factory ApiException.fromDio(DioException error) {
    final response = error.response;
    final statusCode = response?.statusCode;
    final data = response?.data;

    if (data is Map<String, dynamic>) {
      final rawErrors = data['errors'];
      final parsedErrors = <String, List<String>>{};
      if (rawErrors is Map) {
        for (final entry in rawErrors.entries) {
          final key = entry.key.toString();
          final val = entry.value;
          if (val is List) {
            parsedErrors[key] = val.map((e) => e.toString()).toList();
          } else if (val != null) {
            parsedErrors[key] = [val.toString()];
          }
        }
      }

      final firstFieldError = parsedErrors.values.isNotEmpty &&
              parsedErrors.values.first.isNotEmpty
          ? parsedErrors.values.first.first
          : null;

      final message = firstFieldError ??
          data['message']?.toString() ??
          'Request failed ($statusCode).';

      return ApiException(
        message: message,
        statusCode: statusCode,
        errors: parsedErrors,
      );
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      return const ApiException(
        message: 'Cannot reach the server. Check your internet connection.',
      );
    }

    return ApiException(
      message: error.message ?? 'Unexpected network error.',
      statusCode: statusCode,
    );
  }

  @override
  String toString() => message;
}
