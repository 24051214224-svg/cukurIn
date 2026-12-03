import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/formatters/customer_formatters.dart';
import '../../core/routing/app_routes.dart';
import '../../models/customer_notification.dart';
import '../../services/auth_exception.dart';
import '../../services/auth_service.dart';
import '../../services/customer_api_client.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.authService,
    required this.customerApiClient,
  });

  final AuthService authService;
  final CustomerApiClient customerApiClient;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<CustomerNotification>> _notifications;
  List<CustomerNotification>? _loadedNotifications;
  final Set<String> _updatingIds = {};
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _notifications = _loadNotifications();
  }

  Future<List<CustomerNotification>> _loadNotifications() async {
    try {
      final notifications = await widget.customerApiClient.getNotifications();
      _loadedNotifications = notifications;
      return notifications;
    } on InvalidAuthSessionException {
      try {
        await _redirectToLogin();
      } on AuthException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
      rethrow;
    }
  }

  Future<void> _redirectToLogin() async {
    if (_redirectScheduled) {
      return;
    }
    _redirectScheduled = true;
    try {
      await widget.authService.logout();
    } on AuthException {
      _redirectScheduled = false;
      rethrow;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _markAsRead(CustomerNotification notification) async {
    if (notification.isRead || _updatingIds.contains(notification.id)) {
      return;
    }
    setState(() {
      _updatingIds.add(notification.id);
    });

    try {
      final updated = await widget.customerApiClient.markNotificationAsRead(
        notification.id,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _loadedNotifications = _loadedNotifications
            ?.map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
    } on InvalidAuthSessionException {
      try {
        await _redirectToLogin();
      } on AuthException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _updatingIds.remove(notification.id);
        });
      }
    }
  }

  void _retry() {
    setState(() {
      _loadedNotifications = null;
      _notifications = _loadNotifications();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: FutureBuilder<List<CustomerNotification>>(
        future: _notifications,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.midnightNavy),
            );
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            final message = error is AuthException
                ? error.message
                : 'Notifikasi tidak dapat dimuat. Coba lagi.';
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(message, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _retry,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final notifications = _loadedNotifications ?? snapshot.data!;
          if (notifications.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada notifikasi.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: notifications.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final notification = notifications[index];
              final isUpdating = _updatingIds.contains(notification.id);
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                leading: Icon(
                  notification.isRead
                      ? Icons.notifications_none_rounded
                      : Icons.notifications_active_outlined,
                  color: notification.isRead
                      ? AppColors.steelBlue
                      : AppColors.midnightNavy,
                ),
                title: Text(
                  notification.title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: notification.isRead
                        ? FontWeight.w500
                        : FontWeight.w700,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${notification.message}\n'
                    '${formatCustomerDateTime(notification.createdAt)}',
                  ),
                ),
                isThreeLine: true,
                trailing: notification.isRead
                    ? null
                    : isUpdating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        tooltip: 'Tandai telah dibaca',
                        onPressed: () => _markAsRead(notification),
                        icon: const Icon(Icons.check_circle_outline_rounded),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
