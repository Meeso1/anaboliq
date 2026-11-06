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
