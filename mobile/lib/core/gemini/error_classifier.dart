/// Error classification utilities for automatic multi-key failover & model fallback.
library;

import 'package:dio/dio.dart';

const List<String> _quotaKeywords = <String>[
  'quota',
  'rate limit',
  'rate_limit',
  'resource_exhausted',
  'resourceexhausted',
  '429',
  'too many requests',
  'per_day',
  'perday',
  'requests per minute',
];

const List<String> _invalidKeyKeywords = <String>[
  'api_key_invalid',
  'api key not valid',
  'invalid api key',
  'permission_denied',
  'permission denied',
  '403',
  '401',
  'unauthenticated',
  'leaked',
  'reported as leaked',
  'key expired',
];

const List<String> _modelNotFoundKeywords = <String>[
  '404',
  'not found',
  'is not found',
  'not supported',
  'deprecated',
  'does not exist',
  'no longer available',
];

const List<String> _transientKeywords = <String>[
  '500',
  '502',
  '503',
  '504',
  'unavailable',
  'overloaded',
  'deadline exceeded',
  'timed out',
  'timeout',
  'connection',
  'internal error',
  'try again',
];

String extractGeminiErrorMessage(Object error) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final errObj = data['error'];
      if (errObj is Map<String, dynamic>) {
        final msg = errObj['message']?.toString() ?? '';
        final errStatus = errObj['status']?.toString() ?? '';
        final code = errObj['code'] ?? status ?? '';
        if (msg.isNotEmpty) {
          return '[$code $errStatus] $msg'.trim();
        }
      }
    }
    if (status != null) {
      return 'HTTP $status: ${error.message ?? error.type.name}';
    }
    return error.message ?? error.toString();
  }
  return error.toString();
}

bool isQuotaError(Object error) {
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _quotaKeywords.any(msg.contains);
}

bool isInvalidKeyError(Object error) {
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _invalidKeyKeywords.any(msg.contains);
}

bool isModelNotFoundError(Object error) {
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _modelNotFoundKeywords.any(msg.contains);
}

bool isTransientError(Object error) {
  if (error is DioException) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.connectionError) {
      return true;
    }
  }
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _transientKeywords.any(msg.contains);
}

bool isSchemaOrMediaResolutionArgError(Object error) {
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return msg.contains('schema') ||
      msg.contains('json_schema') ||
      msg.contains('invalid_argument') ||
      msg.contains('media_resolution') ||
      msg.contains('mediaresolution');
}
