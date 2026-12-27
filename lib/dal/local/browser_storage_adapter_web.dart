import 'package:web/web.dart' as web;

import '../../core/logs.dart';
import 'browser_storage_adapter.dart';

class _WebBrowserStorageAdapter implements BrowserStorageAdapter {
  @override
  String? readCookie(String name) {
    try {
      return parseCookieFromHeader(web.document.cookie, name);
    } catch (error) {
      logDebug('browser_storage', 'readCookie($name) failed: $error');
      return null;
    }
  }

  @override
  void clearCookies(Iterable<String> names) {
    try {
      const String expired = 'Thu, 01 Jan 1970 00:00:00 GMT';
      final String host = web.window.location.hostname;
      final String pathNow = web.window.location.pathname;
      final Set<String?> domains = <String?>{
        null,
        if (host.isNotEmpty) host,
        if (host.isNotEmpty) '.$host',
        if (host.endsWith('.asodya.com') || host == 'asodya.com') '.asodya.com',
      };
      final Set<String> paths = <String>{'/', if (pathNow.isNotEmpty) pathNow};

      for (final String name in names) {
        for (final String path in paths) {
          for (final String? domain in domains) {
            final String domainPart =
                domain == null ? '' : '; domain=$domain';
            web.document.cookie = '$name=; expires=$expired; path=$path$domainPart';
          }
        }
      }
    } catch (error) {
      logDebug('browser_storage', 'clearCookies failed: $error');
    }
  }

  @override
  String? readSessionValue(String key) {
    try {
      return web.window.sessionStorage.getItem(key);
    } catch (error) {
      logDebug('browser_storage', 'readSessionValue($key) failed: $error');
      return null;
    }
  }

  @override
  void writeSessionValue(String key, String value) {
    try {
      web.window.sessionStorage.setItem(key, value);
    } catch (error) {
      logDebug('browser_storage', 'writeSessionValue($key) failed: $error');
    }
  }

  @override
  void removeSessionValue(String key) {
    try {
      web.window.sessionStorage.removeItem(key);
    } catch (error) {
      logDebug('browser_storage', 'removeSessionValue($key) failed: $error');
    }
  }

  @override
  String? readLocalValue(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (error) {
      logDebug('browser_storage', 'readLocalValue($key) failed: $error');
      return null;
    }
  }

  @override
  void writeLocalValue(String key, String value) {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (error) {
      logDebug('browser_storage', 'writeLocalValue($key) failed: $error');
    }
  }

  @override
  void removeLocalValue(String key) {
    try {
      web.window.localStorage.removeItem(key);
    } catch (error) {
      logDebug('browser_storage', 'removeLocalValue($key) failed: $error');
    }
  }

  @override
  Uri currentUri() {
    try {
      return Uri.parse(web.window.location.href);
    } catch (_) {
      return Uri.base;
    }
  }

  @override
  void redirectTo(Uri target, {bool replace = true}) {
    final String url = target.toString();
    if (replace) {
      web.window.location.replace(url);
    } else {
      web.window.location.assign(url);
    }
  }

  @override
  void replaceBrowserPath(String pathAndQuery) {
    try {
      web.window.history.replaceState(null, '', pathAndQuery);
    } catch (error) {
      logDebug('browser_storage', 'replaceBrowserPath failed: $error');
    }
  }
}

BrowserStorageAdapter createPlatformBrowserStorageAdapter() =>
    _WebBrowserStorageAdapter();
