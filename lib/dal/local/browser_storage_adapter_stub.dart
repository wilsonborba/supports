import 'browser_storage_adapter.dart';

BrowserStorageAdapter createPlatformBrowserStorageAdapter() =>
    InMemoryBrowserStorageAdapter(initialUri: Uri.base);
