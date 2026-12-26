import 'package:http/http.dart' as http;

import 'http_client_factory_stub.dart'
    if (dart.library.js_interop) 'http_client_factory_web.dart' as impl;

/// Creates an HTTP client configured to include wildcard `.asodya.com`
/// browser cookies (`withCredentials = true`) on Flutter Web.
http.Client createGatewayHttpClient() => impl.createCredentialsHttpClient();
