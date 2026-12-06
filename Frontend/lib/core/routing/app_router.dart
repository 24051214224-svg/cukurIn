import 'package:flutter/material.dart';

import '../../screens/admin/admin_dashboard_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/auth/register_screen.dart';
import '../../screens/booking/booking_flow_screen.dart';
import '../../screens/hairstyles/hairstyle_catalog_screen.dart';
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
        return _softRoute(
          settings: settings,
          builder: (_) => LoginScreen(authService: authService),
        );
      case AppRoutes.register:
        return _softRoute(
          settings: settings,
          builder: (_) => RegisterScreen(authService: authService),
        );
      case AppRoutes.session:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => AuthenticatedRoute(
            authService: authService,
            builder: (user) {
              if (user.role == 'admin') {
                return AdminDashboardScreen(
                  customerApiClient: customerApiClient,
                  authService: authService,
                  user: user,
                );
              }
              if (user.role == 'customer') {
                return SessionScreen(
                  authService: authService,
                  customerApiClient: customerApiClient,
                  user: user,
                );
              }
              return const Scaffold(
                body: Center(child: Text('Role akun tidak dikenali.')),
              );
            },
          ),
        );
      case AppRoutes.booking:
        final arguments = settings.arguments;
        final initialBarberId = arguments is String ? arguments : null;
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => AuthenticatedRoute(
            authService: authService,
            builder: (_) => BookingFlowScreen(
              authService: authService,
              customerApiClient: customerApiClient,
              initialBarberId: initialBarberId,
            ),
          ),
        );
      case AppRoutes.hairstyles:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => AuthenticatedRoute(
            authService: authService,
            builder: (user) => user.role == 'customer'
                ? HairstyleCatalogScreen(customerApiClient: customerApiClient)
                : const Scaffold(
                    body: Center(
                      child: Text(
                        'Referensi gaya rambut hanya tersedia untuk pelanggan.',
                      ),
                    ),
                  ),
          ),
        );
      default:
        return null;
    }
  }

  static Route<dynamic> _softRoute({
    required RouteSettings settings,
    required WidgetBuilder builder,
  }) {
    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, animation, secondaryAnimation) =>
          builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = animation.drive(
          CurveTween(curve: Curves.easeOutCubic),
        );
        final slide = animation.drive(
          Tween<Offset>(
            begin: const Offset(0.025, 0),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: slide, child: child),
        );
      },
    );
  }
}
