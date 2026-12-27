import 'browser_storage_adapter_stub.dart'
    if (dart.library.js_interop) 'browser_storage_adapter_web.dart' as impl;

/// Platform abstraction for browser cookies, sessionStorage, location, and navigation.
abstract class BrowserStorageAdapter {
  /// Reads a client-visible cookie value (for example `csrf`).
  String? readCookie(String name);

  /// Expires client-visible cookies on the active host and parent domain.
  void clearCookies(Iterable<String> names);

  /// Reads a string value from browser `sessionStorage`.
  String? readSessionValue(String key);

  /// Writes a string value into browser `sessionStorage`.
  void writeSessionValue(String key, String value);

  /// Removes a string value from browser `sessionStorage`.
  void removeSessionValue(String key);

  /// Reads a string value from browser `localStorage`.
  String? readLocalValue(String key);

  /// Writes a string value into browser `localStorage`.
  void writeLocalValue(String key, String value);

  /// Removes a string value from browser `localStorage`.
  void removeLocalValue(String key);

  /// Returns the current page URI.
  Uri currentUri();

  /// Redirects the browser tab to [target].
  void redirectTo(Uri target, {bool replace = true});

  /// Replaces the browser path and query string without reloading the page.
  void replaceBrowserPath(String pathAndQuery);
}

/// Creates the active platform [BrowserStorageAdapter].
BrowserStorageAdapter createBrowserStorageAdapter() =>
    impl.createPlatformBrowserStorageAdapter();

/// Deterministic in-memory [BrowserStorageAdapter] for unit tests and non-web runtimes.
class InMemoryBrowserStorageAdapter implements BrowserStorageAdapter {
  InMemoryBrowserStorageAdapter({
    Map<String, String>? initialCookies,
    Map<String, String>? initialSessionStorage,
    Map<String, String>? initialLocalStorage,
    Uri? initialUri,
  }) : _cookies = Map<String, String>.from(initialCookies ?? const <String, String>{}),
       _session = Map<String, String>.from(
         initialSessionStorage ?? const <String, String>{},
       ),
       _local = Map<String, String>.from(
         initialLocalStorage ?? const <String, String>{},
       ),
       _uri = initialUri ?? Uri.parse('https://supports.asodya.com/');

  final Map<String, String> _cookies;
  final Map<String, String> _session;
  final Map<String, String> _local;
  Uri _uri;

  /// Last redirect target recorded via [redirectTo].
  Uri? lastRedirectTarget;

  /// Last path written via [replaceBrowserPath].
  String? lastReplacedPath;

  void setCookie(String name, String value) {
    _cookies[name] = value;
  }

  void setCurrentUri(Uri uri) {
    _uri = uri;
  }

  @override
  String? readCookie(String name) => _cookies[name];

  @override
  void clearCookies(Iterable<String> names) {
    for (final String name in names) {
      _cookies.remove(name);
    }
  }

  @override
  String? readSessionValue(String key) => _session[key];

  @override
  void writeSessionValue(String key, String value) {
    _session[key] = value;
  }

  @override
  void removeSessionValue(String key) {
    _session.remove(key);
  }

  @override
  String? readLocalValue(String key) => _local[key];

  @override
  void writeLocalValue(String key, String value) {
    _local[key] = value;
  }

  @override
  void removeLocalValue(String key) {
    _local.remove(key);
  }

  @override
  Uri currentUri() => _uri;

  @override
  void redirectTo(Uri target, {bool replace = true}) {
    lastRedirectTarget = target;
  }

  @override
  void replaceBrowserPath(String pathAndQuery) {
    lastReplacedPath = pathAndQuery;
    final Uri resolved = _uri.resolve(pathAndQuery);
    _uri = resolved;
  }
}

/// Parses a raw `document.cookie` header string and returns the value of [name].
String? parseCookieFromHeader(String rawCookieHeader, String name) {
  if (rawCookieHeader.isEmpty || name.isEmpty) {
    return null;
  }
  for (final String entry in rawCookieHeader.split(';')) {
    final String trimmed = entry.trim();
    final int separator = trimmed.indexOf('=');
    if (separator <= 0) {
      continue;
    }
    final String key = trimmed.substring(0, separator).trim();
    if (key == name) {
      return trimmed.substring(separator + 1).trim();
    }
  }
  return null;
}
