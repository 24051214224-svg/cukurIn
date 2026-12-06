import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'core/config/api_config.dart';
import 'core/routing/app_route_observer.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'services/auth_api_client.dart';
import 'services/auth_service.dart';
import 'services/auth_token_storage.dart';
import 'services/customer_api_client.dart';

void main() {
  final client = http.Client();
  final tokenStorage = SecureAuthTokenStorage();
  final baseUri = ApiConfig.baseUri;
  final authService = AuthService(
    apiClient: AuthApiClient(client: client, baseUri: baseUri),
    tokenStorage: tokenStorage,
  );
  final customerApiClient = CustomerApiClient(
    client: client,
    baseUri: baseUri,
    tokenStorage: tokenStorage,
  );
  runApp(MyApp(authService: authService, customerApiClient: customerApiClient));
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.authService,
    required this.customerApiClient,
  });

  final AuthService authService;
  final CustomerApiClient customerApiClient;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CukurIn',
      theme: AppTheme.light,
      navigatorObservers: [appRouteObserver],
      onGenerateInitialRoutes: (initialRouteName) =>
          AppRouter.onGenerateInitialRoutes(
            initialRouteName,
            authService: authService,
            customerApiClient: customerApiClient,
          ),
      onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
        settings,
        authService: authService,
        customerApiClient: customerApiClient,
      ),
    );
  }
}
