/// Route paths of the history feature (TASK-0003, ADR-0005). The `/history`
/// tab lives inside the navigation shell; a day's sessions and the session
/// detail are pushed OUTSIDE the shell — no bottom navigation bar, with the
/// back button returning to the history tab.
library;

import 'models/history_models.dart'
    show formatDayKey, tryParseDayKey;

/// Path pattern of the day view: every session that started on one local
/// calendar day (`:date` is a `yyyy-MM-dd` day key). Day-level navigation —
/// a day can hold several sessions (docs/specs/session-history.md).
const historyDayRoute = '/history/day/:date';

/// Path pattern of the session detail view (read-only snapshot rendering).
const historySessionRoute = '/history/session/:id';

/// Concrete path of the day view for the local calendar [day].
String historyDayPath(DateTime day) => '/history/day/${formatDayKey(day)}';

/// Concrete path of the detail view for [sessionId].
String historySessionPath(String sessionId) => '/history/session/$sessionId';

/// Parses the `:date` path parameter of [historyDayRoute]; `null` when
/// malformed (the router then shows an error page instead of crashing).
DateTime? parseHistoryDayParam(String param) => tryParseDayKey(param);
