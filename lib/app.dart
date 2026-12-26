import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'core/settings.dart';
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
import 'presentation/frontend/handlers/theme_mode_mapper.dart';
import 'presentation/frontend/widgets/auth_bootstrap_screen.dart';

/// Dependency graph for the Supports web portal.
class SupportsDependencies {
  SupportsDependencies._({
    required this.config,
    required this.gatewayClient,
    required this.versionLoader,
    required this.authController,
    required this.ticketsController,
  });

  factory SupportsDependencies.create({
    SupportsConfig config = defaultSupportsConfig,
    http.Client? httpClient,
    BrowserStorageAdapter? browserStorage,
    bool autoRedirectWhenUnauthenticated = true,
  }) {
    final BrowserStorageAdapter storage =
        browserStorage ?? createBrowserStorageAdapter();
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
      authController: authController,
      ticketsController: ticketsController,
    );
  }

  final SupportsConfig config;
  final GatewayHttpClient gatewayClient;
  final VersionLoader versionLoader;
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
  late final SupportsDependencies _deps;
  late final bool _ownsDeps;

  @override
  void initState() {
    super.initState();
    _ownsDeps = widget.dependencies == null;
    _deps = widget.dependencies ?? SupportsDependencies.create();
    if (widget.autoBootstrap) {
      _deps.authController.bootstrap(initialUri: widget.initialUri);
    }
  }

  @override
  void dispose() {
    if (_ownsDeps) {
      _deps.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ObservableListenable(_deps.authController),
      builder: (BuildContext context, Widget? _) {
        final bool minimal3d =
            _deps.authController.profile?.minimal3dMode ?? false;
        final ThemeMode themeMode = mapUserThemePreference(
          _deps.authController.profile?.themePreference,
        );

        return MaterialApp(
          title: _deps.config.appDisplayName,
          debugShowCheckedModeBanner: false,
          theme: AsodyaTheme.light(minimal3dMode: minimal3d),
          darkTheme: AsodyaTheme.dark(minimal3dMode: minimal3d),
          themeMode: themeMode,
          home: AuthBootstrapScreen(
            authController: _deps.authController,
            ticketsController: _deps.ticketsController,
            openExternalUrl: widget.openExternalUrl,
            avatarImageProviderBuilder: widget.avatarImageProviderBuilder,
          ),
        );
      },
    );
  }
}
