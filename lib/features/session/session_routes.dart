/// Route paths of the session flow, pushed OUTSIDE the navigation shell
/// (ADR-0005): no bottom navigation bar while a workout is running.
library;

/// Path of the pre-start screen. Pushed from the plans screen's "Start
/// workout" action; the query parameter `planId` carries the plan the
/// session is started from.
const sessionNewRoute = '/session/new';

/// Path pattern of the in-workout screen for an existing session.
const sessionIdRoute = '/session/:id';

/// Builds the concrete path of the in-workout screen for [sessionId].
String sessionPath(String sessionId) => '/session/$sessionId';

/// Path pattern of the post-session summary screen, reached via the
/// in-workout screen's Finish action (TASK-0020 wired the route and the
/// entry; TASK-0021 implemented the summary content and the save-to-plan
/// toggle).
const sessionSummaryRoute = '/session/:id/summary';

/// Builds the concrete path of the summary screen for [sessionId].
String sessionSummaryPath(String sessionId) => '/session/$sessionId/summary';
