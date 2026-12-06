import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/session/session_screen.dart';
import '../screens/splash/splash_screen.dart';
import '../services/auth_exception.dart';
import '../services/auth_service.dart';
import '../services/customer_api_client.dart';

class SessionRestoreGate extends StatefulWidget {
  const SessionRestoreGate({
    super.key,
    required this.authService,
    required this.customerApiClient,
  });

  final AuthService authService;
  final CustomerApiClient customerApiClient;

  @override
  State<SessionRestoreGate> createState() => _SessionRestoreGateState();
}

class _SessionRestoreGateState extends State<SessionRestoreGate> {
  late Future<SessionRestoreResult> _restore;

  @override
  void initState() {
    super.initState();
    _restore = widget.authService.restoreSession();
  }

  @override
  void didUpdateWidget(covariant SessionRestoreGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authService != widget.authService) {
      _restore = widget.authService.restoreSession();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SessionRestoreResult>(
      future: _restore,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _SessionRestoreLoadingScreen();
        }

        if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is AuthException
              ? error.message
              : 'Sesi tidak dapat diperiksa. Coba lagi.';
          return _SessionRestoreErrorScreen(
            message: message,
            onRetry: () {
              setState(() {
                _restore = widget.authService.restoreSession();
              });
            },
          );
        }

        final result = snapshot.data!;
        switch (result.status) {
          case SessionRestoreStatus.noToken:
            return const SplashScreen();
          case SessionRestoreStatus.expired:
            return LoginScreen(authService: widget.authService);
          case SessionRestoreStatus.authenticated:
            final user = result.user!;
            if (user.role == 'admin') {
              return AdminDashboardScreen(
                authService: widget.authService,
                customerApiClient: widget.customerApiClient,
                user: user,
              );
            }
            if (user.role == 'customer') {
              return SessionScreen(
                authService: widget.authService,
                customerApiClient: widget.customerApiClient,
                user: user,
              );
            }
            return const Scaffold(
              body: Center(child: Text('Role akun tidak dikenali.')),
            );
        }
      },
    );
  }
}

class _SessionRestoreLoadingScreen extends StatelessWidget {
  const _SessionRestoreLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.coolGrey,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.midnightNavy),
            SizedBox(height: 16),
            Text('Memeriksa sesi Anda...'),
          ],
        ),
      ),
    );
  }
}

class _SessionRestoreErrorScreen extends StatelessWidget {
  const _SessionRestoreErrorScreen({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.coolGrey,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
