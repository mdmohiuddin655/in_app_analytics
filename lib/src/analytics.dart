import 'dart:async';
import 'dart:developer' as dev;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'delegate.dart';
import 'event.dart';
import 'trace.dart';

/// The default analytics name identifier.
const kAnalytics = "ANALYTICS";

/// The main analytics manager used to record events and errors.
class Analytics {
  /// Whether analytics tracking is enabled.
  final bool _enabled;

  final bool logThrowEnabled;

  /// Whether to show logs in the console.
  final bool showLogs;

  /// Whether to show success logs.
  final bool showSuccessLogs;

  /// Whether to include time in log entries.
  final bool showLogTime;

  /// Whether to resolve the source file/line for each log, event and error.
  final bool captureTrace;

  /// The current app version attached to every log, event and error.
  final String? version;

  /// Log level for error entries.
  final int? errorLogLevel;

  /// Log level for success entries.
  final int? successLogLevel;

  /// Sequence number for success logs.
  final int? successSequenceNumber;

  /// Sequence number for error logs.
  final int? errorSequenceNumber;

  /// The analytics logger name.
  final String name;

  /// The analytics delegate implementation.
  final AnalyticsDelegate? delegate;

  /// Private constructor for [Analytics].
  const Analytics._({
    bool enabled = kReleaseMode,
    this.logThrowEnabled = kDebugMode,
    this.showLogs = true,
    this.showSuccessLogs = true,
    this.name = kAnalytics,
    this.showLogTime = false,
    this.captureTrace = true,
    this.version,
    this.errorLogLevel,
    this.successLogLevel,
    this.successSequenceNumber,
    this.errorSequenceNumber,
    this.delegate,
  }) : _enabled = enabled;

  bool get enabled => _enabled && delegate != null;

  static Analytics? _i;

  /// Returns the current [Analytics] instance.
  static Analytics get i => _i ??= Analytics._();

  /// Resolves the caller's source frame when [captureTrace] is enabled.
  AnalyticsTrace? _trace() => captureTrace ? AnalyticsTrace.current() : null;

  /// Writes a formatted log entry.
  void _logs(
    Object? msg, {
    String? name,
    String? reason,
    String? status,
    String? icon,
    String? source,
    String? version,
    int? level,
    int? sequenceNumber,
  }) {
    String log = '';
    if (icon != null && icon.isNotEmpty) {
      log = "$log$icon ";
    }
    if (name != null && name.isNotEmpty) {
      log = "$log$name";
    }
    if (reason != null && reason.isNotEmpty) {
      log = "$log[$reason]";
    }
    if (status != null && status.isNotEmpty) {
      log = "$log => $status";
    }
    if (msg != null) {
      log = "$log:$msg";
    }
    if (version != null && version.isNotEmpty) {
      log = "$log (v$version)";
    }
    if (source != null && source.isNotEmpty) {
      log = "$log\n   ↳ $source";
    }
    dev.log(
      log,
      name: this.name,
      level: level ?? 0,
      time: showLogTime ? DateTime.now() : null,
      sequenceNumber: sequenceNumber,
    );
  }

  void _logSuccess(
    Object? msg, {
    String? name,
    String? reason,
    String? icon,
    String? source,
    String? version,
  }) {
    if (!showSuccessLogs) return;
    _logs(
      msg,
      status: "done!",
      reason: reason,
      icon: icon ?? "✅",
      name: name,
      source: source,
      version: version,
      level: successLogLevel,
      sequenceNumber: successSequenceNumber,
    );
  }

  void _logError(
    Object? msg, {
    String? name,
    String? reason,
    String? icon,
    String? source,
    String? version,
  }) {
    if (!showLogs) return;
    _logs(
      msg,
      status: 'failed!',
      reason: reason,
      icon: icon ?? "️️❌️",
      name: name,
      source: source,
      version: version,
      level: errorLogLevel,
      sequenceNumber: errorSequenceNumber,
    );
  }

  /// Prints an event to the console based on its [AnalyticsEvent.success].
  void _print(AnalyticsEvent event) {
    if (event.success) {
      _logSuccess(
        event.msg,
        name: event.name,
        reason: event.reason,
        icon: event.sign ?? "✅",
        source: event.file,
        version: event.version,
      );
    } else {
      _logError(
        event.msg,
        name: event.name,
        reason: event.reason,
        icon: event.sign ?? "❌",
        source: event.file,
        version: event.version,
      );
    }
  }

  /// Stores a captured error via [AnalyticsDelegate.error].
  void _error(AnalyticsError error, {String? icon}) async {
    try {
      if (enabled) await delegate!.error(error);
      _logError(
        error.msg,
        name: "error",
        icon: icon ?? error.sign ?? "❌",
        source: error.file,
        version: error.version,
      );
    } catch (msg) {
      if (!logThrowEnabled) rethrow;
      _logError(msg, name: "error", icon: "🔥");
    }
  }

  /// Stores an event via [AnalyticsDelegate.event] only.
  void _event(AnalyticsEvent event) async {
    try {
      if (enabled) await delegate!.event(event);
      _print(event);
    } catch (msg) {
      if (!logThrowEnabled) rethrow;
      _logError(msg, name: event.name, icon: "⚠️", reason: event.reason);
    }
  }

  /// Stores a log via [AnalyticsDelegate.log] only.
  void _log(AnalyticsEvent event) async {
    try {
      if (enabled) await delegate!.log(event);
      _print(event);
    } catch (msg) {
      if (!logThrowEnabled) rethrow;
      _logError(msg, name: event.name, icon: "⚠️", reason: event.reason);
    }
  }

  /// Stores a warning via [AnalyticsDelegate.warning] only.
  void _warning(AnalyticsEvent event) async {
    try {
      if (enabled) await delegate!.warning(event);
      _print(event);
    } catch (msg) {
      if (!logThrowEnabled) rethrow;
      _logError(msg, name: event.name, icon: "⚠️", reason: event.reason);
    }
  }

  void _handleWidgetError(FlutterExceptionHandler? handler) {
    FlutterError.onError = (FlutterErrorDetails details) {
      _error(AnalyticsError.error(details, version: version));
      if (handler != null) handler(details);
      if (logThrowEnabled) FlutterError.presentError(details);
      if (enabled) delegate!.widget(details);
    };
  }

  void _handlePlatformError(ErrorCallback? handler) {
    PlatformDispatcher.instance.onError = (e, st) {
      _error(AnalyticsError.platform(e, st, version: version));
      if (handler != null) return handler(e, st);
      if (enabled) delegate!.platform(e, st);
      return !logThrowEnabled;
    };
  }

  /// Initializes analytics globally.
  ///
  /// Example:
  /// ```dart
  /// Analytics.init(
  ///   enabled: true,
  ///   version: "1.4.2+87",
  ///   delegate: MyAnalyticsDelegate(),
  /// );
  /// ```
  static void init({
    bool enabled = kReleaseMode,
    bool logThrowEnabled = kDebugMode,
    String name = kAnalytics,
    bool showLogs = true,
    bool showSuccessLogs = true,
    bool showLogTime = false,
    bool captureTrace = true,
    String? version,
    int? errorLogLevel,
    int? errorSequenceNumber,
    int? successLogLevel,
    int? successSequenceNumber,
    AnalyticsDelegate? delegate,
    FlutterExceptionHandler? widgetError,
    ErrorCallback? platformError,
  }) {
    _i = Analytics._(
      enabled: enabled,
      logThrowEnabled: logThrowEnabled,
      name: name,
      showLogs: showLogs,
      showSuccessLogs: showSuccessLogs,
      showLogTime: showLogTime,
      captureTrace: captureTrace,
      version: version,
      errorLogLevel: errorLogLevel,
      errorSequenceNumber: errorSequenceNumber,
      successLogLevel: successLogLevel,
      successSequenceNumber: successSequenceNumber,
      delegate: delegate,
    );
    i._handleWidgetError(widgetError);
    i._handlePlatformError(platformError);
  }

  /// Stores an analytics event via [AnalyticsDelegate.event] only.
  ///
  /// `status` carries success/failure on [AnalyticsEvent.success].
  static void event(
    String name, {
    String? reason,
    String? msg,
    bool status = true,
    String? icon,
    Map<String, Object>? props,
  }) {
    try {
      i._event(AnalyticsEvent.create(
        name,
        reason: reason,
        msg: msg,
        sign: icon,
        success: status,
        props: props,
        version: i.version,
        trace: i._trace(),
      ));
    } catch (msg) {
      if (i.logThrowEnabled) rethrow;
      i._logError(msg, name: name, icon: "⚠️");
    }
  }

  /// Stores a plain log via [AnalyticsDelegate.log] only.
  static void log(
    String name,
    String reason, {
    bool status = true,
    String? msg,
  }) {
    final trace = i._trace();
    try {
      i._log(AnalyticsEvent.create(
        name,
        reason: reason,
        msg: msg,
        success: status,
        sign: status ? '👌' : "❌",
        version: i.version,
        trace: trace,
      ));
    } catch (msg) {
      if (i.logThrowEnabled) rethrow;
      i._logError(msg, name: name, reason: reason, icon: "❌🟡");
    }
  }

  /// Stores a warning via [AnalyticsDelegate.warning] only.
  static void warning(
    String name,
    String reason, {
    bool status = true,
    String? msg,
  }) {
    final trace = i._trace();
    try {
      i._warning(AnalyticsEvent.create(
        name,
        reason: reason,
        msg: msg,
        success: status,
        sign: status ? '🟡' : "⚠️",
        version: i.version,
        trace: trace,
      ));
    } catch (msg) {
      if (i.logThrowEnabled) rethrow;
      i._logError(msg, name: name, reason: reason, icon: "⚠️");
    }
  }

  /// Executes a synchronous function and logs the result via
  /// [AnalyticsDelegate.log]. 🟢 on success, 🔴 on failure.
  static void call(
    VoidCallback callback, {
    String? name,
    String? reason,
    String? msg,
  }) {
    final trace = i._trace();
    try {
      callback();
      i._log(AnalyticsEvent.create(
        name ?? 'call',
        reason: reason,
        msg: msg,
        success: true,
        sign: "🟢",
        version: i.version,
        trace: trace,
      ));
    } catch (e) {
      if (i.logThrowEnabled) rethrow;
      i._log(AnalyticsEvent.create(
        name ?? 'call',
        reason: reason,
        msg: e.toString(),
        success: false,
        sign: "🔴",
        version: i.version,
        trace: trace,
      ));
    }
  }

  /// Executes an asynchronous function and logs the result via
  /// [AnalyticsDelegate.log]. 🟢 on success, 🔴 on failure.
  static Future<void> callAsync(
    AsyncCallback callback, {
    String? name,
    String? reason,
    String? msg,
  }) async {
    final trace = i._trace();
    try {
      await callback();
      i._log(AnalyticsEvent.create(
        name ?? 'call_async',
        reason: reason,
        msg: msg,
        success: true,
        sign: "🟢",
        version: i.version,
        trace: trace,
      ));
    } catch (e) {
      if (i.logThrowEnabled) rethrow;
      i._log(AnalyticsEvent.create(
        name ?? 'call_async',
        reason: reason,
        msg: e.toString(),
        success: false,
        sign: "🔴",
        version: i.version,
        trace: trace,
      ));
    }
  }

  /// Executes a synchronous function and logs the result via
  /// [AnalyticsDelegate.log]. 🎯 on success, 🔥 on failure.
  static T? execute<T extends Object?>(
    T? Function() callback, {
    String? name,
    String? reason,
    String? msg,
  }) {
    final trace = i._trace();
    try {
      final result = callback();
      i._log(AnalyticsEvent.create(
        name ?? "execute",
        reason: reason,
        msg: msg,
        success: true,
        sign: '🎯',
        version: i.version,
        trace: trace,
      ));
      return result;
    } catch (e) {
      if (i.logThrowEnabled) rethrow;
      i._log(AnalyticsEvent.create(
        name ?? "execute",
        reason: reason,
        msg: e.toString(),
        success: false,
        sign: "🔥",
        version: i.version,
        trace: trace,
      ));
      return null;
    }
  }

  /// Executes an asynchronous function and logs the result via
  /// [AnalyticsDelegate.log]. 🎯 on success, 🔥 on failure.
  static Future<T?> future<T extends Object?>(
    Future<T?> Function() callback, {
    String? name,
    String? reason,
    String? msg,
  }) async {
    final trace = i._trace();
    try {
      final result = await callback();
      i._log(AnalyticsEvent.create(
        name ?? "future",
        reason: reason,
        msg: msg,
        success: true,
        sign: '🎯',
        version: i.version,
        trace: trace,
      ));
      return result;
    } catch (e) {
      if (i.logThrowEnabled) rethrow;
      i._log(AnalyticsEvent.create(
        name ?? "future",
        reason: reason,
        msg: e.toString(),
        success: false,
        sign: "🔥",
        version: i.version,
        trace: trace,
      ));
      return null;
    }
  }

  /// Executes a stream and logs the result via [AnalyticsDelegate.log].
  /// 🚀 on success, ⚠️ on failure.
  static Stream<T?> stream<T extends Object?>(
    Stream<T?> Function() callback, {
    String? name,
    String? reason,
    String? msg,
  }) async* {
    final trace = i._trace();
    try {
      yield* callback();
      i._log(AnalyticsEvent.create(
        name ?? "stream",
        reason: reason,
        msg: msg,
        success: true,
        sign: '🚀',
        version: i.version,
        trace: trace,
      ));
    } catch (e) {
      if (i.logThrowEnabled) rethrow;
      i._log(AnalyticsEvent.create(
        name ?? "stream",
        reason: reason,
        msg: e.toString(),
        success: false,
        sign: "⚠️",
        version: i.version,
        trace: trace,
      ));
      yield null;
    }
  }
}
