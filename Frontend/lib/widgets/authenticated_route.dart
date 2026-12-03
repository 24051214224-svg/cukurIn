import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/routing/app_routes.dart';
import '../models/auth_session.dart';
import '../services/auth_exception.dart';
import '../services/auth_service.dart';

class AuthenticatedRoute extends StatefulWidget {
  const AuthenticatedRoute({
    super.key,
    required this.authService,
    required this.builder,
  });

  final AuthService authService;
  final Widget Function(AuthenticatedUser user) builder;

  @override
  State<AuthenticatedRoute> createState() => _AuthenticatedRouteState();
}

class _AuthenticatedRouteState extends State<AuthenticatedRoute> {
  late Future<SessionRestoreResult> _sessionCheck;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _sessionCheck = widget.authService.restoreSession();
  }

  @override
  void didUpdateWidget(covariant AuthenticatedRoute oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authService != widget.authService) {
      _sessionCheck = widget.authService.restoreSession();
    }
  }

  void _redirectToLogin() {
    if (_redirectScheduled) {
      return;
    }
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        ModalRoute.withName(AppRoutes.initial),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SessionRestoreResult>(
      future: _sessionCheck,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _SessionLoadingScreen();
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          final message = error is AuthException
              ? error.message
              : 'Sesi tidak dapat diperiksa. Coba lagi.';
          return _SessionErrorScreen(
            message: message,
            onRetry: () {
              setState(() {
                _sessionCheck = widget.authService.restoreSession();
              });
            },
          );
        }
        final result = snapshot.data!;
        if (result.status == SessionRestoreStatus.authenticated &&
            result.user != null) {
          return widget.builder(result.user!);
        }

        _redirectToLogin();
        return const _SessionLoadingScreen();
      },
    );
  }
}

class _SessionLoadingScreen extends StatelessWidget {
  const _SessionLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.coolGrey,
      body: Center(
        child: CircularProgressIndicator(color: AppColors.midnightNavy),
      ),
    );
  }
}

class _SessionErrorScreen extends StatelessWidget {
  const _SessionErrorScreen({required this.message, required this.onRetry});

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
