import '../../session/models/session_models.dart';

/// View-model helpers of the history feature (TASK-0003,
/// docs/specs/session-history.md). Pure functions over the session feature's
/// DTOs — the history screens reuse [SessionDetailSummary]/[SessionSummary]
/// instead of defining parallel types, and this file adds what history needs
/// on top: local-day grouping (calendar) and total-time formatting.

/// Truncates [date] to midnight of its local calendar day — the day key the
/// history feature groups and navigates by.
DateTime dayKeyOf(DateTime date) => DateTime(date.year, date.month, date.day);

/// Local calendar day of an epoch-millis timestamp (a session's
/// `started_at`/`finished_at`).
DateTime dayKeyFromMillis(int millis) =>
    dayKeyOf(DateTime.fromMillisecondsSinceEpoch(millis));

/// True when both date-times fall on the same local calendar day.
bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Zero-padded `yyyy-MM-dd` key of a local day — used as the calendar day
/// cell/test key and as the `/history/day/:date` route parameter.
String formatDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}'
    '-${day.month.toString().padLeft(2, '0')}'
    '-${day.day.toString().padLeft(2, '0')}';

/// Parses a `yyyy-MM-dd` key back to local midnight; `null` for malformed
/// input. Parsed manually because [DateTime.parse] interprets a date-only
/// string as **UTC**, which would shift the day in non-UTC timezones.
DateTime? tryParseDayKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final parsed = DateTime(year, month, day);
  // Reject silent normalization such as 2026-02-31 → March 3.
  if (parsed.month != month || parsed.day != day) return null;
  return parsed;
}

/// Groups sessions by the local calendar day they started on, preserving the
/// caller's session order within each day (the history overview is newest
/// first, so each day's list is newest first too). The calendar derives its
/// day markers from the map's keys.
Map<DateTime, List<SessionDetailSummary>> sessionsByDay(
  List<SessionDetailSummary> sessions,
) {
  final byDay = <DateTime, List<SessionDetailSummary>>{};
  for (final session in sessions) {
    (byDay[dayKeyFromMillis(session.session.startedAt)] ??= []).add(session);
  }
  return byDay;
}

/// Total elapsed wall-clock milliseconds of a session at [nowMillis]:
/// `finished_at - started_at` once finished, `now - started_at` (elapsed
/// so far) while still running (ADR-0002 rule 4 — never stored separately).
int sessionTotalMillis(SessionSummary session, int nowMillis) =>
    (session.finishedAt ?? nowMillis) - session.startedAt;

/// Formats elapsed wall-clock milliseconds as `h:mm:ss`, or `mm:ss` under
/// one hour.
String formatElapsedTime(int millis) {
  final totalSeconds = millis < 0 ? 0 : millis ~/ 1000;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final mmss =
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  return hours > 0 ? '$hours:$mmss' : mmss;
}
