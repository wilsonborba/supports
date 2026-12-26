import 'dart:developer' as developer;

import 'settings.dart';

/// Log severity levels for the Supports application.
enum SupportLogLevel {
  debug('DEBUG'),
  info('INFO'),
  warning('WARNING'),
  error('ERROR');

  const SupportLogLevel(this.label);

  final String label;
}

/// Output callback for formatted structured log lines.
typedef SupportLogSink = void Function(String line);

/// Canonical DDD logger (`lib/core/logs.dart`).
///
/// Emits RFC 3339 UTC timestamped lines with level, app slug, module, and
/// message. Debug messages are emitted only when [developmentMode] is true.
class SupportsLogger {
  SupportsLogger({
    bool? developmentMode,
    SupportLogSink? sink,
    DateTime Function()? clock,
  }) : _developmentMode = developmentMode ?? defaultSupportsConfig.developmentMode,
       _sink = sink ?? _defaultSink,
       _clock = clock ?? _defaultClock;

  final bool _developmentMode;
  final SupportLogSink _sink;
  final DateTime Function() _clock;

  static void _defaultSink(String line) {
    developer.log(line, name: 'supports');
  }

  static DateTime _defaultClock() => DateTime.now().toUtc();

  void debug(String module, String message) {
    if (!_developmentMode) {
      return;
    }
    _emit(SupportLogLevel.debug, module, message);
  }

  void info(String module, String message) {
    _emit(SupportLogLevel.info, module, message);
  }

  void warning(String module, String message) {
    _emit(SupportLogLevel.warning, module, message);
  }

  void error(String module, String message, [Object? error]) {
    final String text = error == null ? message : '$message ($error)';
    _emit(SupportLogLevel.error, module, text);
  }

  void _emit(SupportLogLevel level, String module, String message) {
    final String timestamp = _clock().toUtc().toIso8601String();
    final String cleanModule = module.trim().isEmpty ? 'core' : module.trim();
    _sink('$timestamp [${level.label}] [supports] [$cleanModule] $message');
  }
}

/// Shared default logger instance.
SupportsLogger supportsLogger = SupportsLogger();

void logDebug(String module, String message) =>
    supportsLogger.debug(module, message);

void logInfo(String module, String message) =>
    supportsLogger.info(module, message);

void logWarning(String module, String message) =>
    supportsLogger.warning(module, message);

void logError(String module, String message, [Object? error]) =>
    supportsLogger.error(module, message, error);
