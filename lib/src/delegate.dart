import 'package:flutter/cupertino.dart';

import 'event.dart';

/// Defines a delegate to handle analytics operations.
///
/// Success is optional, failure is guaranteed:
/// - `Analytics.event` (success) → [event]
/// - `Analytics.log` and the function wrappers (success) → [log]
/// - `Analytics.warning` (success) → [warning]
/// - any failed event/operation → [failure] (must persist remotely)
/// - captured errors → [error] (must persist remotely)
///
/// The success sinks are only invoked while tracking is enabled and may be
/// no-ops remotely. [failure] and [error] are invoked whenever a delegate
/// exists, so failures are never dropped.
abstract class AnalyticsDelegate {
  /// Stores a successful analytics event. Remote persistence is optional.
  Future<void> event(AnalyticsEvent event);

  /// Stores a successful log entry. Remote persistence is optional.
  Future<void> log(AnalyticsEvent event);

  /// Stores any failed event or operation. Must persist remotely.
  Future<void> failure(AnalyticsEvent event);

  /// Stores a captured error. Must persist remotely.
  Future<void> error(AnalyticsError error);

  /// Stores a successful warning entry. Remote persistence is optional.
  Future<void> warning(AnalyticsEvent event) async {}

  void platform(Object error, StackTrace stackTrace) {}

  void widget(FlutterErrorDetails details) {}
}
