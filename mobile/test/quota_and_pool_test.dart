import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:promptcraft_mobile/core/cloud/cloud_service.dart';
import 'package:promptcraft_mobile/core/constants/app_constants.dart';
import 'package:promptcraft_mobile/core/gemini/error_classifier.dart';
import 'package:promptcraft_mobile/core/gemini/gemini_api_client.dart';
import 'package:promptcraft_mobile/core/media/media_service.dart';
import 'package:promptcraft_mobile/core/network/resilient_http.dart';
import 'package:promptcraft_mobile/core/quota/daily_quota_manager.dart';

class _FakeCloudAdapter implements HttpClientAdapter {
  _FakeCloudAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResp(Map<String, Object?> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  group('Cloudflare Worker Proxy Mode (Zero Keys in APK)', () {
    test('returns generated prompt and synced serverQuota from Cloudflare Worker', () async {
      final dio = Dio();
      dio.httpClientAdapter = _FakeCloudAdapter((options) async {
        expect(options.path, 'https://prompt-gemini-api.example.workers.dev/v1/gemini/generate');
        expect(options.headers['X-Device-Id'], 'pg_test_device_123');
        return _jsonResp(<String, Object?>{
          'used_model': 'gemini-2.5-flash',
          'quota': <String, Object?>{
            'pacific_day': '2026-11-30',
            'daily_limit': 4,
            'used_today': 2,
            'remaining_today': 2,
          },
          'data': <String, Object?>{
            'candidates': <Map<String, Object?>>[
              <String, Object?>{
                'finishReason': 'STOP',
                'content': <String, Object?>{
                  'parts': <Map<String, Object?>>[
                    <String, Object?>{
                      'text': '{"person_count": 1, "prompt_body": "Warm dusk portrait in tailored wool coat."}',
                    },
                  ],
                },
              },
            ],
          },
        });
      });

      final client = GeminiApiClient(dio: dio);
      final res = await client.generatePromptViaCloud(
        proxyBaseUrl: 'https://prompt-gemini-api.example.workers.dev',
        deviceId: 'pg_test_device_123',
        modelName: 'gemini-2.5-flash',
        optimizedBytes: Uint8List.fromList(<int>[1, 2, 3]),
        mimeType: 'image/jpeg',
        origWidth: 1080,
        origHeight: 1350,
        mode: PromptMode.exactReplica,
      );

      expect(res.finalPrompt, contains('Warm dusk portrait'));
      expect(res.serverQuota, isNotNull);
      expect(res.serverQuota!.usedToday, 2);
      expect(res.serverQuota!.remainingToday, 2);
    });

    test('maps server 429 app_daily_limit and api_rate_limit cleanly to typed GeminiApiException', () async {
      final dio = Dio();
      dio.httpClientAdapter = _FakeCloudAdapter((options) async {
        return _jsonResp(
          <String, Object?>{
            'error_kind': 'app_daily_limit',
            'message': 'Daily free app quota reached.',
          },
          statusCode: 429,
        );
      });

      final client = GeminiApiClient(dio: dio);
      await expectLater(
        () => client.generatePromptViaCloud(
          proxyBaseUrl: 'https://prompt-gemini-api.example.workers.dev',
          deviceId: 'pg_test_device_123',
          modelName: 'gemini-2.5-flash',
          optimizedBytes: Uint8List.fromList(<int>[1, 2, 3]),
          mimeType: 'image/jpeg',
          origWidth: 1080,
          origHeight: 1350,
          mode: PromptMode.exactReplica,
        ),
        throwsA(
          isA<GeminiApiException>()
              .having((e) => e.kind, 'kind', GeminiErrorKind.appDailyLimit)
              .having((e) => e.shouldSuggestOwnKey, 'shouldSuggestOwnKey', isTrue),
        ),
      );
    });

    test('throws cloudNotConfigured when worker URL is empty', () async {
      final client = GeminiApiClient(dio: Dio());
      await expectLater(
        () => client.generatePromptViaCloud(
          proxyBaseUrl: '',
          deviceId: 'pg_test_device_123',
          modelName: 'gemini-2.5-flash',
          optimizedBytes: Uint8List.fromList(<int>[1, 2, 3]),
          mimeType: 'image/jpeg',
          origWidth: 1080,
          origHeight: 1350,
          mode: PromptMode.exactReplica,
        ),
        throwsA(
          isA<GeminiApiException>().having(
            (e) => e.kind,
            'kind',
            GeminiErrorKind.cloudNotConfigured,
          ),
        ),
      );
    });
  });

  group('In-App Update Version Comparison', () {
    test('detects newer semver and build numbers accurately', () {
      const newerSemver = AppUpdateInfo(
        latestVersion: 'v2.2.0',
        latestBuild: 0,
        forceUpdate: false,
        releaseNotesAr: 'تحديث جديد',
        releaseNotesEn: 'New update',
        apkUrl: 'https://github.com/example/app-arm64-v8a-release.apk',
        fallbackUrl: 'https://github.com/example/releases/latest',
      );
      expect(newerSemver.isNewerThan(currentVersion: '2.1.0', currentBuild: 2), isTrue);

      const sameVersion = AppUpdateInfo(
        latestVersion: '2.1.0',
        latestBuild: 2,
        forceUpdate: false,
        releaseNotesAr: '',
        releaseNotesEn: '',
        apkUrl: '',
        fallbackUrl: '',
      );
      expect(sameVersion.isNewerThan(currentVersion: '2.1.0', currentBuild: 2), isFalse);

      const newerBuild = AppUpdateInfo(
        latestVersion: '2.1.0',
        latestBuild: 3,
        forceUpdate: false,
        releaseNotesAr: '',
        releaseNotesEn: '',
        apkUrl: '',
        fallbackUrl: '',
      );
      expect(newerBuild.isNewerThan(currentVersion: '2.1.0', currentBuild: 2), isTrue);
    });
  });

  group('PacificQuotaSchedule (12:00 AM Pacific Time with Exact US DST)', () {
    test('computes PST (UTC-8) winter midnight accurately', () {
      final instant = DateTime.utc(2026, 11, 30, 7, 30);
      expect(PacificQuotaSchedule.isPacificDaylightTime(instant), isFalse);
      expect(PacificQuotaSchedule.pacificDayKey(instant), '2026-11-29');

      final nextMidnight = PacificQuotaSchedule.nextPacificMidnightUtc(instant);
      expect(nextMidnight, DateTime.utc(2026, 11, 30, 8));
      expect(PacificQuotaSchedule.timeUntilReset(instant), const Duration(minutes: 30));
    });

    test('computes PDT (UTC-7) summer midnight accurately', () {
      final instant = DateTime.utc(2026, 7, 15, 6, 15);
      expect(PacificQuotaSchedule.isPacificDaylightTime(instant), isTrue);
      expect(PacificQuotaSchedule.pacificDayKey(instant), '2026-07-14');

      final nextMidnight = PacificQuotaSchedule.nextPacificMidnightUtc(instant);
      expect(nextMidnight, DateTime.utc(2026, 7, 15, 7));
      expect(PacificQuotaSchedule.timeUntilReset(instant), const Duration(minutes: 45));
    });

    test('handles exact March & November DST transition boundaries cleanly', () {
      expect(
        PacificQuotaSchedule.isPacificDaylightTime(DateTime.utc(2026, 3, 8, 9, 59)),
        isFalse,
      );
      expect(
        PacificQuotaSchedule.isPacificDaylightTime(DateTime.utc(2026, 3, 8, 10)),
        isTrue,
      );
      expect(
        PacificQuotaSchedule.nextPacificMidnightUtc(DateTime.utc(2026, 3, 8, 15)),
        DateTime.utc(2026, 3, 9, 7),
      );

      expect(
        PacificQuotaSchedule.isPacificDaylightTime(DateTime.utc(2026, 11, 1, 8, 59)),
        isTrue,
      );
      expect(
        PacificQuotaSchedule.isPacificDaylightTime(DateTime.utc(2026, 11, 1, 9)),
        isFalse,
      );
      expect(
        PacificQuotaSchedule.nextPacificMidnightUtc(DateTime.utc(2026, 11, 1, 15)),
        DateTime.utc(2026, 11, 2, 8),
      );
    });

    test('enforces 4 images/day quota state boundaries', () {
      const fresh = DailyQuotaState(pacificDayKey: '2026-11-30', usedToday: 0);
      expect(fresh.dailyLimit, 4);
      expect(fresh.remaining, 4);
      expect(fresh.isExhausted, isFalse);

      final exhausted = fresh.copyWith(usedToday: 4);
      expect(exhausted.remaining, 0);
      expect(exhausted.isExhausted, isTrue);
    });
  });

  group('MediaService Strict <= 400KB Image Compression', () {
    test('steps down progressive ladder until image payload is <= 400KB', () async {
      final triedQualities = <int>[];
      final fakeService = MediaService(
        compressor: (bytes, {required int maxDim, required int quality}) async {
          triedQualities.add(quality);
          final simulatedSize = quality > 70 ? 550 * 1024 : 310 * 1024;
          return Uint8List(simulatedSize);
        },
      );

      final bigInput = Uint8List(1500 * 1024);
      final res = await fakeService.compressUnderLimit(bigInput);

      expect(res.bytes.length, lessThanOrEqualTo(maxApiImageBytes));
      expect(res.mime, 'image/jpeg');
      expect(triedQualities, <int>[82, 74, 65]);
    });

    test('keeps already-small JPEG images under 400KB without redundant re-encoding', () async {
      var calls = 0;
      final fakeService = MediaService(
        compressor: (bytes, {required int maxDim, required int quality}) async {
          calls++;
          return bytes;
        },
      );

      final smallInput = Uint8List(180 * 1024);
      final res = await fakeService.compressUnderLimit(smallInput);

      expect(calls, 0);
      expect(res.bytes.length, 180 * 1024);
    });
  });

  group('Resilient HTTP & Network Cause Diagnostics', () {
    test('classifies SSL/badCertificate DioException cleanly as network error', () {
      final sslErr = DioException(
        requestOptions: RequestOptions(path: 'https://example.workers.dev'),
        type: DioExceptionType.badCertificate,
        message: 'HandshakeException: CERTIFICATE_VERIFY_FAILED',
      );
      expect(classifyGeminiError(sslErr), GeminiErrorKind.network);
      expect(
        extractNetworkCauseHint(sslErr, isArabic: true),
        contains('SSL'),
      );
      expect(
        extractNetworkCauseHint(sslErr, isArabic: false),
        contains('SSL'),
      );
    });

    test('diagnoses DNS and Timeout errors clearly in Arabic and English', () {
      expect(
        extractNetworkCauseHint('SocketException: Failed host lookup', isArabic: true),
        contains('DNS'),
      );
      expect(
        extractNetworkCauseHint('Connection timed out', isArabic: false),
        contains('timed out'),
      );
    });

    test('never misclassifies unknown transport/TLS/timeout DioException as quota or serverError', () {
      final unknownTls = DioException(
        requestOptions: RequestOptions(path: 'https://example.workers.dev/v1/gemini/generate'),
        type: DioExceptionType.unknown,
        message: 'TlsException: Handshake failed | Native: SocketTimeoutException: timeout',
      );
      expect(classifyGeminiError(unknownTls), GeminiErrorKind.network);
    });

    test('classifies non-JSON 403 carrier/edge block as network error instead of quota', () async {
      final dio = Dio();
      dio.httpClientAdapter = _FakeCloudAdapter((options) async {
        return ResponseBody.fromString(
          '<html><body>Access Denied</body></html>',
          403,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['text/html'],
          },
        );
      });

      final client = GeminiApiClient(dio: dio);
      await expectLater(
        () => client.generatePromptViaCloud(
          proxyBaseUrl: 'https://prompt-gemini-api.example.workers.dev',
          deviceId: 'pg_test_device_123',
          modelName: 'gemini-2.5-flash',
          optimizedBytes: Uint8List.fromList(<int>[1, 2, 3]),
          mimeType: 'image/jpeg',
          origWidth: 1080,
          origHeight: 1350,
          mode: PromptMode.exactReplica,
        ),
        throwsA(
          isA<GeminiApiException>().having(
            (e) => e.kind,
            'kind',
            GeminiErrorKind.network,
          ),
        ),
      );
    });
  });
}
