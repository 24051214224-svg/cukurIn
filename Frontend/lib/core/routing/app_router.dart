import 'package:flutter/material.dart';

import '../../screens/auth/login_screen.dart';
import '../../screens/auth/register_screen.dart';
import '../../screens/booking/booking_flow_screen.dart';
import '../../screens/session/session_screen.dart';
import '../../services/auth_service.dart';
import '../../services/customer_api_client.dart';
import '../../widgets/authenticated_route.dart';
import '../../widgets/session_restore_gate.dart';
import 'app_routes.dart';

abstract final class AppRouter {
  static List<Route<dynamic>> onGenerateInitialRoutes(
    String initialRouteName, {
    required AuthService authService,
    required CustomerApiClient customerApiClient,
  }) {
    final initialRoute = onGenerateRoute(
      RouteSettings(name: initialRouteName),
      authService: authService,
      customerApiClient: customerApiClient,
    );
    if (initialRoute != null) {
      return [initialRoute];
    }

    final fallbackRoute = onGenerateRoute(
      const RouteSettings(name: AppRoutes.initial),
      authService: authService,
      customerApiClient: customerApiClient,
    );
    return [fallbackRoute!];
  }

  static Route<dynamic>? onGenerateRoute(
    RouteSettings settings, {
    required AuthService authService,
    required CustomerApiClient customerApiClient,
  }) {
    switch (settings.name) {
      case AppRoutes.initial:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => SessionRestoreGate(
            authService: authService,
            customerApiClient: customerApiClient,
          ),
        );
      case AppRoutes.login:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => LoginScreen(authService: authService),
        );
      case AppRoutes.register:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => RegisterScreen(authService: authService),
        );
      case AppRoutes.session:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => AuthenticatedRoute(
            authService: authService,
            builder: (user) => SessionScreen(
              authService: authService,
              customerApiClient: customerApiClient,
              user: user,
            ),
          ),
        );
      case AppRoutes.booking:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => AuthenticatedRoute(
            authService: authService,
            builder: (_) =>
                BookingFlowScreen(
                  authService: authService,
                  customerApiClient: customerApiClient,
                ),
          ),
        );
      default:
        return null;
    }
  }
}
