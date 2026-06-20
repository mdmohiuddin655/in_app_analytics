import 'dart:io';

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'trace.dart';

/// Returns the current platform identifier as a string.
/// Supported values: `web`, `wasm`, `android`, `ios`, `fuchsia`, `macos`, `windows`, `linux`.
String? get _platform => kIsWeb
    ? "web"
    : kIsWasm
        ? 'wasm'
        : Platform.isAndroid
            ? "android"
            : Platform.isIOS
                ? "ios"
                : Platform.isFuchsia
                    ? "fuchsia"
                    : Platform.isMacOS
                        ? "macos"
                        : Platform.isWindows
                            ? "windows"
                            : Platform.isLinux
                                ? "linux"
                                : null;

/// Defines possible types of analytics errors.
enum AnalyticsErrorType {
  /// Represents an [AssertionError].
  assertion,

  /// Represents a runtime widget error or exception.
  widget,

  /// Represents a platform-level error.
  platform;

  /// Parses a [source] value into an [AnalyticsErrorType] if possible.
  static AnalyticsErrorType? parse(Object? source) {
    try {
      return values.firstWhere((e) {
        if (e == source) return true;
        if (e.index == source) return true;
        if (e.name == source) return true;
        return false;
      });
    } catch (_) {
      return null;
    }
  }
}

/// Represents an analytics error, including time, platform, version,
/// source location and details.
class AnalyticsError {
  /// The timestamp when the error occurred.
  final String? time;

  /// The platform where the error occurred.
  final String? platform;

  /// The app version when the error occurred.
  final String? version;

  /// The error message.
  final String? msg;

  /// The error sign.
  final String? sign;

  /// Additional error details or stack trace.
  final String? details;

  /// The resolved source frame that caused this error.
  final AnalyticsTrace? trace;

  /// The type of the analytics error.
  final AnalyticsErrorType? type;

  /// Creates an empty [AnalyticsError] instance.
  const AnalyticsError.empty() : this();

  /// Creates a new [AnalyticsError].
  const AnalyticsError({
    this.time,
    this.platform,
    this.version,
    this.msg,
    this.sign,
    this.details,
    this.trace,
    this.type,
  });

  /// Creates an error report from a [FlutterErrorDetails] object.
  factory AnalyticsError.error(FlutterErrorDetails details, {String? version}) {
    return AnalyticsError(
      platform: _platform,
      version: version,
      time: DateTime.now().toIso8601String(),
      msg: details.exception.toString(),
      details: details.exceptionAsString(),
      trace: AnalyticsTrace.of(details.stack),
      sign: details.exception is AssertionError
          ? "🧨"
          : details.exception is Exception || details.exception is Error
              ? "🚨"
              : "💥",
      type: details.exception is AssertionError
          ? AnalyticsErrorType.assertion
          : AnalyticsErrorType.widget,
    );
  }

  /// Creates a platform-specific error report from an [exception] and [stackTrace].
  factory AnalyticsError.platform(
    Object exception,
    StackTrace stackTrace, {
    String? version,
  }) {
    return AnalyticsError(
      platform: _platform,
      version: version,
      time: DateTime.now().toIso8601String(),
      type: AnalyticsErrorType.platform,
      sign: "🛑",
      msg: exception.toString(),
      details: stackTrace.toString(),
      trace: AnalyticsTrace.of(stackTrace),
    );
  }

  /// Parses a JSON-like [Map] into an [AnalyticsError] instance.
  factory AnalyticsError.parse(Object? source) {
    if (source is! Map || source.isEmpty) return AnalyticsError.empty();
    final time = source['time'];
    final platform = source['platform'];
    final version = source['version'];
    final msg = source['msg'];
    final sign = source['sign'];
    final details = source['details'];
    final type = source['type'];
    final trace = source['trace'];
    return AnalyticsError(
      time: time is String ? time : null,
      platform: platform is String ? platform : null,
      version: version is String ? version : null,
      msg: msg is String ? msg : null,
      sign: sign is String ? sign : null,
      details: details is String ? details : null,
      trace: trace == null ? null : AnalyticsTrace.parse(trace),
      type: AnalyticsErrorType.parse(type),
    );
  }

  /// A compact location pointing at the file that caused this error.
  String? get file => trace?.location;

  /// Returns this object as a JSON-compatible [Map].
  Map<String, dynamic>? get json {
    final x = {
      if ((time ?? '').isNotEmpty) "time": time,
      if ((platform ?? '').isNotEmpty) "platform": platform,
      if ((version ?? '').isNotEmpty) "version": version,
      if ((msg ?? '').isNotEmpty) "msg": msg,
      if ((sign ?? '').isNotEmpty) "sign": sign,
      if (type != null) "type": type?.name,
      if ((file ?? '').isNotEmpty) "file": file,
      if (trace?.json != null) "trace": trace?.json,
      if (details != null) "details": details,
    };
    return x.isEmpty ? null : x;
  }

  @override
  String toString() {
    final at = file != null ? " @ $file" : "";
    final v = (version ?? '').isNotEmpty ? " (v$version)" : "";
    return "$AnalyticsError($sign ${type?.name ?? 'error'}: $msg$at$v - $details)";
  }
}

/// Represents a logged analytics event.
class AnalyticsEvent {
  /// The event name.
  final String name;

  /// The event reason.
  final String? reason;

  /// The timestamp in milliseconds.
  final int time;

  /// The platform where the event was logged.
  final String? platform;

  /// The app version when the event was logged.
  final String? version;

  /// Whether the underlying operation succeeded.
  final bool success;

  /// An optional event message.
  final String? msg;

  /// The optional message sign.
  final String? sign;

  /// The resolved source frame that emitted this event.
  final AnalyticsTrace? trace;

  /// Optional custom event properties.
  final Map<String, Object>? props;
  final Map<String, Object>? extra;

  /// Creates an empty [AnalyticsEvent].
  const AnalyticsEvent.empty() : this._(name: '');

  /// Creates a new analytics event.
  const AnalyticsEvent._({
    required this.name,
    this.reason,
    this.time = 0,
    this.success = true,
    this.sign,
    this.platform,
    this.version,
    this.msg,
    this.trace,
    this.props,
    this.extra,
  });

  /// Creates an [AnalyticsEvent] from the current time and platform.
  factory AnalyticsEvent.create(
    String name, {
    String? reason,
    String? sign,
    String? msg,
    String? version,
    bool success = true,
    AnalyticsTrace? trace,
    Map<String, Object>? props,
  }) {
    return AnalyticsEvent._(
      platform: _platform,
      version: version,
      success: success,
      time: DateTime.now().millisecondsSinceEpoch,
      name: name,
      reason: reason,
      sign: sign ?? "✅",
      msg: msg,
      trace: trace,
      props: props,
    );
  }

  factory AnalyticsEvent.params(String name, Map<String, Object> parameters) {
    return AnalyticsEvent._(name: name, extra: parameters);
  }

  /// Parses a JSON-like [Map] into an [AnalyticsEvent].
  factory AnalyticsEvent.parse(Object? source) {
    if (source is! Map || source.isEmpty) return AnalyticsEvent.empty();
    final name = source['name'];
    if (name is! String || name.isEmpty) return AnalyticsEvent.empty();
    final time = source['time'];
    final reason = source['reason'];
    final platform = source['platform'];
    final version = source['version'];
    final success = source['success'];
    final sign = source['sign'];
    final msg = source['msg'];
    final props = source['props'];
    final trace = source['trace'];
    return AnalyticsEvent._(
      name: name,
      time: time is num ? time.toInt() : 0,
      platform: platform is String ? platform : null,
      version: version is String ? version : null,
      success: success is bool ? success : true,
      reason: reason is String ? reason : null,
      sign: sign is String ? sign : null,
      msg: msg is String ? msg : null,
      trace: trace == null ? null : AnalyticsTrace.parse(trace),
      props: props is Map
          ? props.map((k, v) => MapEntry(k.toString(), v.toString()))
          : null,
    );
  }

  Map<String, Object>? _filter(Map<String, Object>? props) {
    if (props == null || props.isEmpty) return null;
    Object? value(Object? v) {
      if (v is num) return v;
      if (v is String) return v;
      if (v is bool) return v;
      if (v is EventItem) return v.asMap();
      if (v is Iterable) {
        return v.map(value).toList();
      }
      if (v is Map) {
        return v.map((k, v) {
          return MapEntry(k.toString(), value(v));
        });
      }
      return null;
    }

    final entries = props.entries.map((e) {
      final k = e.key;
      final v = value(e.value);
      if (v == null) return null;
      return MapEntry(k, v);
    }).whereType<MapEntry<String, Object>>();
    return Map.fromEntries(entries);
  }

  /// A compact location pointing at the file that emitted this event.
  String? get file => trace?.location;

  /// Returns this event as a JSON-compatible [Map].
  Map<String, dynamic>? get json {
    final props = _filter(this.props);
    final extra = _filter(this.extra);
    final x = {
      if (name.isNotEmpty) "name": name,
      if (time > 0) "time": time,
      if ((platform ?? '').isNotEmpty) "platform": platform,
      if ((version ?? '').isNotEmpty) "version": version,
      "success": success,
      if ((reason ?? '').isNotEmpty) "reason": reason,
      if ((sign ?? '').isNotEmpty) "sign": sign,
      if ((msg ?? '').isNotEmpty) "msg": msg,
      if ((file ?? '').isNotEmpty) "file": file,
      if (trace?.json != null) "trace": trace?.json,
      if (props != null && props.isNotEmpty)
        "props": props
      else if (extra != null && extra.isNotEmpty)
        "props": extra,
    };
    return x.isEmpty ? null : x;
  }

  @override
  String toString() {
    final at = file != null ? " @ $file" : "";
    final v = (version ?? '').isNotEmpty ? " (v$version)" : "";
    final s = success ? '' : " !failed";
    return "$AnalyticsEvent($sign $name${reason != null ? "[$reason]" : ''}$s: $msg$at$v)";
  }
}
