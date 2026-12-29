import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'core/i18n/supports_strings.dart';
import 'core/settings.dart';
import 'dal/local/browser_file_adapter.dart';
import 'dal/local/browser_storage_adapter.dart';
import 'dal/remote/auth_session_client.dart';
import 'dal/remote/gateway_http_client.dart';
import 'dal/remote/support_api_client.dart';
import 'dal/remote/support_metrics_client.dart';
import 'dal/remote/version_loader.dart';
import 'domain/controllers/auth_session_controller.dart';
import 'domain/controllers/support_tickets_controller.dart';
import 'domain/repositories/auth_repository.dart';
import 'domain/repositories/support_metrics_repository.dart';
import 'domain/repositories/support_repository.dart';
import 'domain/services/auth_session_service.dart';
import 'domain/services/support_metrics_service.dart';
import 'domain/services/support_ticket_service.dart';
import 'presentation/frontend/handlers/observable_listenable.dart';
import 'presentation/frontend/handlers/support_reports_adapter.dart';
import 'presentation/frontend/handlers/theme_mode_mapper.dart';
import 'presentation/frontend/widgets/auth_bootstrap_screen.dart';

/// Dependency graph for the Supports web portal.
class SupportsDependencies {
  SupportsDependencies._({
    required this.config,
    required this.gatewayClient,
    required this.versionLoader,
    required this.browserStorage,
    required this.fileAdapter,
    required this.authController,
    required this.ticketsController,
  });

  factory SupportsDependencies.create({
    SupportsConfig config = defaultSupportsConfig,
    http.Client? httpClient,
    BrowserStorageAdapter? browserStorage,
    BrowserFileAdapter? browserFileAdapter,
    bool autoRedirectWhenUnauthenticated = false,
  }) {
    final BrowserStorageAdapter storage =
        browserStorage ?? createBrowserStorageAdapter();
    final BrowserFileAdapter files =
        browserFileAdapter ?? createBrowserFileAdapter();
    final GatewayHttpClient gateway = GatewayHttpClient(
      config: config,
      httpClient: httpClient,
      browserStorage: storage,
    );
    final AuthSessionClient authClient = AuthSessionClient(
      gatewayClient: gateway,
    );
    final SupportApiClient supportClient = SupportApiClient(
      gatewayClient: gateway,
    );
    final SupportMetricsClient metricsClient = SupportMetricsClient(
      gatewayClient: gateway,
    );

    final AuthRepository authRepository = RemoteAuthRepository(
      client: authClient,
      browserStorage: storage,
    );
    final SupportRepository supportRepository = RemoteSupportRepository(
      client: supportClient,
    );
    final SupportMetricsRepository metricsRepository =
        RemoteSupportMetricsRepository(client: metricsClient);

    final AuthSessionService authService = AuthSessionService(
      repository: authRepository,
      config: config,
    );
    final SupportTicketService ticketService = SupportTicketService(
      repository: supportRepository,
    );
    final SupportMetricsService metricsService = SupportMetricsService(
      repository: metricsRepository,
    );

    final VersionLoader versionLoader = VersionLoader(
      client: httpClient,
      config: config,
      baseUriResolver: storage.currentUri,
    );

    final AuthSessionController authController = AuthSessionController(
      authService: authService,
      loadVersion: versionLoader.load,
      config: config,
      autoRedirectWhenUnauthenticated: autoRedirectWhenUnauthenticated,
    );
    final SupportTicketsController ticketsController = SupportTicketsController(
      ticketService: ticketService,
      metricsService: metricsService,
    );

    return SupportsDependencies._(
      config: config,
      gatewayClient: gateway,
      versionLoader: versionLoader,
      browserStorage: storage,
      fileAdapter: files,
      authController: authController,
      ticketsController: ticketsController,
    );
  }

  final SupportsConfig config;
  final GatewayHttpClient gatewayClient;
  final VersionLoader versionLoader;
  final BrowserStorageAdapter browserStorage;
  final BrowserFileAdapter fileAdapter;
  final AuthSessionController authController;
  final SupportTicketsController ticketsController;

  void dispose() {
    authController.dispose();
    ticketsController.dispose();
    gatewayClient.close();
    versionLoader.close();
  }
}

/// Root Flutter widget for the Supports portal (`supports.asodya.com`).
class SupportsApp extends StatefulWidget {
  const SupportsApp({
    super.key,
    this.dependencies,
    this.initialUri,
    this.autoBootstrap = true,
    this.openExternalUrl,
    this.avatarImageProviderBuilder,
  });

  final SupportsDependencies? dependencies;
  final Uri? initialUri;
  final bool autoBootstrap;
  final Future<void> Function(Uri uri)? openExternalUrl;
  final ImageProvider<Object> Function(Uri uri)? avatarImageProviderBuilder;

  @override
  State<SupportsApp> createState() => _SupportsAppState();
}

class _SupportsAppState extends State<SupportsApp> {
  static const String _themeStorageKey = 'supports.theme_mode';
  static const String _languageStorageKey = 'supports.language_code';

  late final SupportsDependencies _deps;
  late final bool _ownsDeps;
  late final ObservableListenable _authListenable;
  final ValueNotifier<int> _uiRevision = ValueNotifier<int>(0);
  ThemeMode? _themeModeOverride;
  String _languageCode = 'en';

  @override
  void initState() {
    super.initState();
    _ownsDeps = widget.dependencies == null;
    _deps = widget.dependencies ?? SupportsDependencies.create();
    _authListenable = ObservableListenable(_deps.authController);
    _restorePersistedPreferences();
    if (widget.autoBootstrap) {
      _deps.authController.bootstrap(initialUri: widget.initialUri);
    }
  }

  void _restorePersistedPreferences() {
    final String? savedTheme =
        _deps.browserStorage.readLocalValue(_themeStorageKey)?.trim().toLowerCase();
    if (savedTheme == 'light') {
      _themeModeOverride = ThemeMode.light;
    } else if (savedTheme == 'dark') {
      _themeModeOverride = ThemeMode.dark;
    }

    final String? savedLang =
        _deps.browserStorage.readLocalValue(_languageStorageKey);
    if (savedLang != null && savedLang.trim().isNotEmpty) {
      _languageCode = SupportsLanguage.fromCode(savedLang).code;
    }
  }

  @override
  void dispose() {
    _uiRevision.dispose();
    if (_ownsDeps) {
      _deps.dispose();
    }
    super.dispose();
  }

  ThemeMode _resolvedThemeMode() {
    return _themeModeOverride ??
        mapUserThemePreference(
          _deps.authController.profile?.themePreference,
        );
  }

  void _handleToggleTheme() {
    final ThemeMode currentMode = _resolvedThemeMode();
    final Brightness platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final bool isCurrentlyDark = currentMode == ThemeMode.dark ||
        (currentMode == ThemeMode.system &&
            platformBrightness == Brightness.dark);
    final ThemeMode nextMode =
        isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    _deps.browserStorage.writeLocalValue(
      _themeStorageKey,
      nextMode == ThemeMode.dark ? 'dark' : 'light',
    );
    _themeModeOverride = nextMode;
    _uiRevision.value++;
    setState(() {});
  }

  void _handleSelectLanguage(String code) {
    final String normalized = SupportsLanguage.fromCode(code).code;
    _deps.browserStorage.writeLocalValue(_languageStorageKey, normalized);
    if (_languageCode == normalized) {
      return;
    }
    _languageCode = normalized;
    _uiRevision.value++;
    setState(() {});
  }

  Route<void> _buildRootRoute(RouteSettings _) {
    return MaterialPageRoute<void>(
      builder: (_) => ValueListenableBuilder<int>(
        valueListenable: _uiRevision,
        builder: (BuildContext _, int _, Widget? _) {
          return AuthBootstrapScreen(
            authController: _deps.authController,
            ticketsController: _deps.ticketsController,
            fileAdapter: _deps.fileAdapter,
            browserStorage: _deps.browserStorage,
            languageCode: _languageCode,
            onSelectLanguage: _handleSelectLanguage,
            onToggleTheme: _handleToggleTheme,
            openExternalUrl: widget.openExternalUrl,
            avatarImageProviderBuilder: widget.avatarImageProviderBuilder,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _authListenable,
      builder: (BuildContext context, Widget? _) {
        final bool minimal3d =
            _deps.authController.profile?.minimal3dMode ?? false;
        final ThemeMode resolvedThemeMode = _resolvedThemeMode();

        return MaterialApp(
          title: _deps.config.appDisplayName,
          debugShowCheckedModeBanner: false,
          theme: SupportReportsAdapter.buildTheme(
            brightness: Brightness.light,
            minimal3dMode: minimal3d,
          ),
          darkTheme: SupportReportsAdapter.buildTheme(
            brightness: Brightness.dark,
            minimal3dMode: minimal3d,
          ),
          themeMode: resolvedThemeMode,
          onGenerateRoute: _buildRootRoute,
          onUnknownRoute: _buildRootRoute,
        );
      },
    );
  }
}
