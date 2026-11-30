/// Daily Free App Quota Manager (4 images/day) synchronized with
/// 12:00 AM Pacific Time (America/Los_Angeles, PST/PDT DST-aware)
/// and displayed automatically in the user's local country timezone.
library;

import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';

/// Pure-Dart US Pacific Time (PST UTC-8 / PDT UTC-7) calculator with exact DST rules.
///
/// US Daylight Saving Time rules (effective 2007+):
/// - Starts: 2nd Sunday in March at 02:00 AM PST (10:00 UTC)
/// - Ends:   1st Sunday in November at 02:00 AM PDT (09:00 UTC)
class PacificQuotaSchedule {
  const PacificQuotaSchedule._();

  static DateTime _dstStartUtc(int year) {
    final march1 = DateTime.utc(year, 3, 1);
    final firstSundayDay = 1 + ((DateTime.sunday - march1.weekday) % 7);
    final secondSundayDay = firstSundayDay + 7;
    return DateTime.utc(year, 3, secondSundayDay, 10);
  }

  static DateTime _dstEndUtc(int year) {
    final nov1 = DateTime.utc(year, 11, 1);
    final firstSundayDay = 1 + ((DateTime.sunday - nov1.weekday) % 7);
    return DateTime.utc(year, 11, firstSundayDay, 9);
  }

  /// Returns true if [utcInstant] falls within US Pacific Daylight Time (UTC-7).
  static bool isPacificDaylightTime(DateTime utcInstant) {
    final utc = utcInstant.toUtc();
    final start = _dstStartUtc(utc.year);
    final end = _dstEndUtc(utc.year);
    return !utc.isBefore(start) && utc.isBefore(end);
  }

  /// Current UTC offset in hours for US Pacific Time (-7 during PDT, -8 during PST).
  static int pacificOffsetHours(DateTime utcInstant) =>
      isPacificDaylightTime(utcInstant) ? -7 : -8;

  /// Returns the Pacific wall-clock date/time (represented in a UTC DateTime container).
  static DateTime toPacificWallClock(DateTime instant) {
    final utc = instant.toUtc();
    return utc.add(Duration(hours: pacificOffsetHours(utc)));
  }

  /// Canonical YYYY-MM-DD key representing the current calendar day in Pacific Time.
  static String pacificDayKey([DateTime? now]) {
    final wall = toPacificWallClock(now ?? DateTime.now().toUtc());
    final y = wall.year.toString().padLeft(4, '0');
    final m = wall.month.toString().padLeft(2, '0');
    final d = wall.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Exact UTC instant of the NEXT 12:00 AM (00:00) Pacific Time reset.
  static DateTime nextPacificMidnightUtc([DateTime? now]) {
    final utc = (now ?? DateTime.now().toUtc()).toUtc();
    final wall = toPacificWallClock(utc);
    // Next calendar day in Pacific Time (handles month/year rollovers safely)
    final nextDay = DateTime.utc(wall.year, wall.month, wall.day + 1);
    // DST transitions happen at 02:00 AM, never at midnight (00:00),
    // so probing 08:00 UTC on nextDay determines whether that midnight is PST (-8) or PDT (-7).
    final probeUtc = DateTime.utc(nextDay.year, nextDay.month, nextDay.day, 8);
    final offsetAtMidnight = isPacificDaylightTime(probeUtc) ? -7 : -8;
    // Midnight Pacific = 00:00 Pacific => UTC hour = -offsetAtMidnight (7 for PDT, 8 for PST)
    return DateTime.utc(
      nextDay.year,
      nextDay.month,
      nextDay.day,
      -offsetAtMidnight,
    );
  }

  /// Next 12:00 AM Pacific reset converted automatically to the user's device/country local time.
  static DateTime nextResetLocal([DateTime? now]) =>
      nextPacificMidnightUtc(now).toLocal();

  /// Duration remaining until the next 12:00 AM Pacific Time reset.
  static Duration timeUntilReset([DateTime? now]) {
    final utc = (now ?? DateTime.now().toUtc()).toUtc();
    final diff = nextPacificMidnightUtc(utc).difference(utc);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Formats a local [DateTime] cleanly as 12-hour clock time for Arabic or English UI.
  static String formatLocalResetTime(
    DateTime localTime, {
    required String lang,
  }) {
    final hour24 = localTime.hour;
    final minute = localTime.minute.toString().padLeft(2, '0');
    final isPm = hour24 >= 12;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;

    if (lang == 'ar') {
      final period = isPm ? 'م' : 'ص';
      return '$hour12:$minute $period';
    }
    final period = isPm ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  /// Formats remaining duration until reset cleanly for Arabic or English UI.
  static String formatRemainingDuration(
    Duration duration, {
    required String lang,
  }) {
    final totalMinutes = duration.inMinutes.clamp(0, 24 * 60);
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;

    if (lang == 'ar') {
      if (hours > 0 && mins > 0) return '$hours س $mins د';
      if (hours > 0) return '$hours س';
      return '${mins == 0 ? 1 : mins} د';
    }
    if (hours > 0 && mins > 0) return '${hours}h ${mins}m';
    if (hours > 0) return '${hours}h';
    return '${mins == 0 ? 1 : mins}m';
  }
}

/// Reason why the app proactively recommends switching to (or adding) a personal API key.
enum OwnKeySuggestionReason {
  appDailyLimitReached,
  apiRateLimit,
  apiDailyQuota,
  serviceBusy,
}

@immutable
class DailyQuotaState {
  const DailyQuotaState({
    required this.pacificDayKey,
    required this.usedToday,
    this.dailyLimit = appDailyFreeImageLimit,
  });

  final String pacificDayKey;
  final int usedToday;
  final int dailyLimit;

  int get remaining => (dailyLimit - usedToday).clamp(0, dailyLimit);
  bool get isExhausted => usedToday >= dailyLimit;
  double get usageProgress =>
      dailyLimit <= 0 ? 1.0 : (usedToday / dailyLimit).clamp(0.0, 1.0);

  DailyQuotaState copyWith({
    String? pacificDayKey,
    int? usedToday,
    int? dailyLimit,
  }) {
    return DailyQuotaState(
      pacificDayKey: pacificDayKey ?? this.pacificDayKey,
      usedToday: usedToday ?? this.usedToday,
      dailyLimit: dailyLimit ?? this.dailyLimit,
    );
  }
}
