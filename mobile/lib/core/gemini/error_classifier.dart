/// Smart Gemini API error classification for automatic failover,
/// rate-limit / daily-quota recognition, and own-key suggestions.
library;

import 'package:dio/dio.dart';

import '../cloud/cloud_service.dart';

/// Structured error categories recognized across all Gemini API & Cloud Proxy calls.
enum GeminiErrorKind {
  appDailyLimit,
  dailyQuota,
  rateLimit,
  invalidKey,
  modelUnavailable,
  cloudNotConfigured,
  network,
  safetyBlocked,
  serverError,
  unknown,
}

/// Typed exception thrown by [GeminiApiClient] so UI layers can react cleanly
/// (e.g., suggest adding a personal API key when daily quota or 429 hits).
class GeminiApiException implements Exception {
  const GeminiApiException({
    required this.kind,
    required this.technicalDetail,
    this.usedBuiltInKeys = false,
    this.serverQuota,
  });

  final GeminiErrorKind kind;
  final String technicalDetail;
  final bool usedBuiltInKeys;
  final CloudQuotaSnapshot? serverQuota;

  bool get isQuotaOrRateLimit =>
      kind == GeminiErrorKind.appDailyLimit ||
      kind == GeminiErrorKind.dailyQuota ||
      kind == GeminiErrorKind.rateLimit;

  bool get shouldSuggestOwnKey =>
      isQuotaOrRateLimit || kind == GeminiErrorKind.cloudNotConfigured;

  @override
  String toString() => technicalDetail;
}

const List<String> _dailyQuotaKeywords = <String>[
  'per_day',
  'perday',
  'per day',
  'daily',
  'rpd',
  'generaterequestsperday',
  'requests_per_day',
  'requests per day',
  'free_tier_requests',
  'limit: 0',
];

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
  'per day',
  'per_minute',
  'requests per minute',
  'requests per day',
  'tokens per minute',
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
  'api_key_service_blocked',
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

const List<String> _networkKeywords = <String>[
  'socketexception',
  'sockettimeoutexception',
  'connectexception',
  'failed to connect',
  'failed host lookup',
  'unknownhostexception',
  'network is unreachable',
  'network unreachable',
  'connection refused',
  'connection reset',
  'connection closed',
  'connection abort',
  'software caused connection',
  'broken pipe',
  'handshakeexception',
  'sslhandshakeexception',
  'sslexception',
  'sslpeerunverified',
  'tlsexception',
  'ioexception',
  'eofexception',
  'certificate_verify_failed',
  'certpathvalidatorexception',
  'certpath',
  'trust anchor',
  'not yet valid',
  'no address associated',
  'connection error',
  'badcertificate',
  'timed out',
  'timeout',
];

const List<String> _transientKeywords = <String>[
  '500',
  '502',
  '503',
  '504',
  'unavailable',
  'overloaded',
  'deadline exceeded',
  'internal error',
  'try again',
];

const List<String> _safetyKeywords = <String>[
  'empty response',
  'block reason',
  'safety',
  'prohibited_content',
  'recitation',
];

String extractGeminiErrorMessage(Object error) {
  if (error is GeminiApiException) {
    return error.technicalDetail;
  }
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
    final parts = <String>[
      if (error.message != null && error.message!.trim().isNotEmpty)
        error.message!.trim(),
      if (error.error != null &&
          !((error.message ?? '').contains(error.error.toString())))
        error.error.toString(),
    ];
    return parts.isEmpty ? error.toString() : parts.join(' · ');
  }
  return error.toString();
}

bool isDailyQuotaError(Object error) {
  if (error is GeminiApiException) {
    return error.kind == GeminiErrorKind.dailyQuota;
  }
  if (error is DioException && error.response == null) return false;
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  if (_dailyQuotaKeywords.any(msg.contains)) return true;
  if (error is DioException && error.response?.statusCode == 429) {
    final raw = error.response?.data?.toString().toLowerCase() ?? '';
    if (_dailyQuotaKeywords.any(raw.contains)) return true;
  }
  return false;
}

bool isQuotaError(Object error) {
  if (error is GeminiApiException) {
    return error.isQuotaOrRateLimit;
  }
  if (error is DioException && error.response == null) return false;
  if (error is DioException && error.response?.statusCode == 429) {
    return true;
  }
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _quotaKeywords.any(msg.contains);
}

bool isRateLimitError(Object error) =>
    isQuotaError(error) && !isDailyQuotaError(error);

bool isInvalidKeyError(Object error) {
  if (error is GeminiApiException) {
    return error.kind == GeminiErrorKind.invalidKey;
  }
  if (error is DioException) {
    if (error.response == null) return false;
    final status = error.response?.statusCode;
    if (status == 401 || status == 403) return true;
  }
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _invalidKeyKeywords.any(msg.contains);
}

bool isModelNotFoundError(Object error) {
  if (error is GeminiApiException) {
    return error.kind == GeminiErrorKind.modelUnavailable;
  }
  if (error is DioException) {
    if (error.response == null) return false;
    if (error.response?.statusCode == 404) return true;
  }
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _modelNotFoundKeywords.any(msg.contains);
}

bool isNetworkError(Object error) {
  if (error is GeminiApiException) {
    return error.kind == GeminiErrorKind.network;
  }
  if (error is DioException) {
    // Any non-cancelled DioException without an HTTP response is ALWAYS a transport/network error
    if (error.response == null && !CancelToken.isCancel(error)) {
      return true;
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.badCertificate) {
      return true;
    }
  }
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  return _networkKeywords.any(msg.contains);
}

bool isTransientError(Object error) {
  if (error is DioException) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.connectionError) {
      return true;
    }
    final status = error.response?.statusCode ?? 0;
    if (status >= 500 && status <= 504) return true;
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

/// Classifies any API/network error into a structured [GeminiErrorKind].
GeminiErrorKind classifyGeminiError(Object error) {
  if (error is GeminiApiException) return error.kind;
  // Always detect transport / TLS / DNS / timeout errors BEFORE quota or server classification!
  if (isNetworkError(error)) return GeminiErrorKind.network;
  if (isDailyQuotaError(error)) return GeminiErrorKind.dailyQuota;
  if (isQuotaError(error)) return GeminiErrorKind.rateLimit;
  if (isInvalidKeyError(error)) return GeminiErrorKind.invalidKey;
  if (isModelNotFoundError(error)) return GeminiErrorKind.modelUnavailable;
  final msg = extractGeminiErrorMessage(error).toLowerCase();
  if (_safetyKeywords.any(msg.contains)) return GeminiErrorKind.safetyBlocked;
  if (isTransientError(error)) return GeminiErrorKind.serverError;
  return GeminiErrorKind.unknown;
}
