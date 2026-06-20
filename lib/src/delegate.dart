import 'package:flutter/cupertino.dart';

import 'event.dart';

/// Defines a delegate to handle analytics operations.
///
/// Each public `Analytics` API maps to exactly one sink:
/// - `Analytics.event` → [event]
/// - `Analytics.log` and the function wrappers → [log]
/// - `Analytics.warning` → [warning]
/// - captured errors → [error] (with [widget] / [platform] hooks)
///
/// Success/failure is carried on [AnalyticsEvent.success], so a failed
/// `event` still arrives through [event]; inspect the flag to branch.
abstract class AnalyticsDelegate {
  /// Called to store an analytics event (successful or failed).
  Future<void> event(AnalyticsEvent event);

  /// Called to store a plain log entry, including function-wrapper results.
  Future<void> log(AnalyticsEvent event);

  /// Called to store a captured error.
  Future<void> error(AnalyticsError error);

  /// Called to store a warning entry.
  Future<void> warning(AnalyticsEvent event) async {}

  /// Legacy failure sink, no longer used by the default routing.
  ///
  /// Kept for backward compatibility and manual dispatch. Prefer inspecting
  /// [AnalyticsEvent.success] inside [event] or [log] instead.
  Future<void> failure(AnalyticsEvent event) async {}

  void platform(Object error, StackTrace stackTrace) {}

  void widget(FlutterErrorDetails details) {}
}
