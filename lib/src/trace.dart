/// A single, parsed frame extracted from a [StackTrace].
///
/// Used by the analytics engine to determine the exact source file, line and
/// member responsible for an event or error, so issues can always be traced
/// back to the file that caused them.
class AnalyticsTrace {
  /// The uri scheme, e.g. `package`, `dart` or `file`.
  final String? scheme;

  /// The owning package name, e.g. `lovora`.
  final String? package;

  /// The path within the package, e.g. `src/feature/foo.dart`.
  final String? path;

  /// The file name only, e.g. `foo.dart`.
  final String? file;

  /// The full source uri, e.g. `package:lovora/src/feature/foo.dart`.
  final String? uri;

  /// The line number within the file.
  final int? line;

  /// The column number within the line.
  final int? column;

  /// The enclosing member, e.g. `FooController.load`.
  final String? member;

  /// Creates a new [AnalyticsTrace].
  const AnalyticsTrace({
    this.scheme,
    this.package,
    this.path,
    this.file,
    this.uri,
    this.line,
    this.column,
    this.member,
  });

  /// Creates an empty [AnalyticsTrace].
  const AnalyticsTrace.empty() : this();

  /// The package name of this analytics engine, skipped while resolving frames.
  static const String _self = "in_app_analytics";

  static final RegExp _memberPattern = RegExp(r'^#\d+\s+(.+?)\s+\(');

  static final RegExp _framePattern = RegExp(
    r'((?:package|dart|file):[^\s()]+\.dart)(?::(\d+))?(?::(\d+))?',
  );

  /// Whether this trace holds no usable location.
  bool get isEmpty => (uri ?? '').isEmpty;

  /// Whether this trace holds a usable location.
  bool get isNotEmpty => !isEmpty;

  /// A compact location string, e.g. `package:lovora/src/foo.dart:42:13`.
  String? get location {
    if ((uri ?? '').isEmpty) return null;
    final l = line != null ? ":$line" : "";
    final c = line != null && column != null ? ":$column" : "";
    return "$uri$l$c";
  }

  static AnalyticsTrace _fromUri(
    String uri, {
    String? member,
    int? line,
    int? column,
  }) {
    String? scheme;
    String? package;
    String? path;
    String? file;
    if (uri.startsWith("package:")) {
      scheme = "package";
      final rest = uri.substring(8);
      final slash = rest.indexOf("/");
      if (slash >= 0) {
        package = rest.substring(0, slash);
        path = rest.substring(slash + 1);
      } else {
        path = rest;
      }
    } else if (uri.startsWith("dart:")) {
      scheme = "dart";
      final rest = uri.substring(5);
      package = rest.split("/").first;
      path = rest;
    } else if (uri.startsWith("file:")) {
      scheme = "file";
      path = uri;
    } else {
      path = uri;
    }
    if ((path ?? '').isNotEmpty) {
      final segments = path!.split("/");
      file = segments.isNotEmpty ? segments.last : path;
    }
    return AnalyticsTrace(
      scheme: scheme,
      package: package,
      path: path,
      file: file,
      uri: uri,
      line: line,
      column: column,
      member: member,
    );
  }

  static AnalyticsTrace? _line(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final hit = _framePattern.firstMatch(value);
    if (hit == null) return null;
    final uri = hit.group(1);
    if (uri == null || uri.isEmpty) return null;
    final line = hit.group(2);
    final column = hit.group(3);
    final member = _memberPattern.firstMatch(value)?.group(1)?.trim();
    return _fromUri(
      uri,
      member: member,
      line: line == null ? null : int.tryParse(line),
      column: column == null ? null : int.tryParse(column),
    );
  }

  /// Resolves the most relevant frame from [trace].
  ///
  /// SDK, framework and analytics-internal frames are skipped so the returned
  /// frame points at the file that actually triggered the event or error.
  static AnalyticsTrace? of(
    StackTrace? trace, {
    Set<String> exclude = const {},
    bool skipSdk = true,
    bool skipFlutter = true,
  }) {
    if (trace == null) return null;
    final lines = trace.toString().split("\n");
    AnalyticsTrace? fallback;
    for (final raw in lines) {
      final frame = _line(raw);
      if (frame == null || frame.isEmpty) continue;
      fallback ??= frame;
      if (skipSdk && frame.scheme == "dart") continue;
      final package = frame.package ?? '';
      if (package == _self) continue;
      if (skipFlutter && package == "flutter") continue;
      if (exclude.contains(package)) continue;
      return frame;
    }
    return fallback;
  }

  /// Resolves the caller of the current synchronous execution point.
  static AnalyticsTrace? current({
    Set<String> exclude = const {},
    bool skipFlutter = true,
  }) {
    return of(
      StackTrace.current,
      exclude: exclude,
      skipFlutter: skipFlutter,
    );
  }

  /// Parses a JSON-like [Map] into an [AnalyticsTrace].
  factory AnalyticsTrace.parse(Object? source) {
    if (source is! Map || source.isEmpty) return const AnalyticsTrace.empty();
    final scheme = source["scheme"];
    final package = source["package"];
    final path = source["path"];
    final file = source["file"];
    final uri = source["uri"];
    final line = source["line"];
    final column = source["column"];
    final member = source["member"];
    return AnalyticsTrace(
      scheme: scheme is String ? scheme : null,
      package: package is String ? package : null,
      path: path is String ? path : null,
      file: file is String ? file : null,
      uri: uri is String ? uri : null,
      line: line is num ? line.toInt() : null,
      column: column is num ? column.toInt() : null,
      member: member is String ? member : null,
    );
  }

  /// Returns this trace as a JSON-compatible [Map].
  Map<String, dynamic>? get json {
    final x = {
      if ((scheme ?? '').isNotEmpty) "scheme": scheme,
      if ((package ?? '').isNotEmpty) "package": package,
      if ((path ?? '').isNotEmpty) "path": path,
      if ((file ?? '').isNotEmpty) "file": file,
      if ((uri ?? '').isNotEmpty) "uri": uri,
      if (line != null) "line": line,
      if (column != null) "column": column,
      if ((member ?? '').isNotEmpty) "member": member,
    };
    return x.isEmpty ? null : x;
  }

  @override
  String toString() => location ?? "$AnalyticsTrace.empty()";
}
