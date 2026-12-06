import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routing/app_route_observer.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../models/admin_barber.dart';
import '../../models/auth_session.dart';
import '../../models/booking.dart';
import '../../services/auth_exception.dart';
import '../../services/auth_service.dart';
import '../../services/customer_api_client.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_status_badge.dart';
import 'admin_bookings_screen.dart';
import 'admin_catalog_screen.dart';
import 'admin_hairstyles_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    required this.authService,
    required this.user,
    required this.customerApiClient,
  });

  final AuthService authService;
  final AuthenticatedUser user;
  final CustomerApiClient customerApiClient;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with WidgetsBindingObserver, RouteAware {
  bool _isLoggingOut = false;
  bool _isRefreshingDashboard = false;
  bool _isRouteActive = true;
  bool _isAppResumed = true;
  ModalRoute<dynamic>? _observedRoute;
  _DashboardData? _loadedDashboardData;
  String? _dashboardSyncError;
  Timer? _bookingRefreshTimer;
  late Future<_DashboardData> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dashboardFuture = _loadDashboardData();
    _bookingRefreshTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refreshBookingsInBackground(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _observedRoute) {
      if (_observedRoute != null) {
        appRouteObserver.unsubscribe(this);
      }
      _observedRoute = route;
      _isRouteActive = route.isCurrent;
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPush() {
    _isRouteActive = true;
  }

  @override
  void didPushNext() {
    _isRouteActive = false;
  }

  @override
  void didPopNext() {
    _isRouteActive = true;
    _refreshDashboard();
  }

  @override
  void didPop() {
    _isRouteActive = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    if (_isAppResumed) {
      _refreshDashboard();
    }
  }

  bool get _canPoll => mounted && _isRouteActive && _isAppResumed;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appRouteObserver.unsubscribe(this);
    _bookingRefreshTimer?.cancel();
    super.dispose();
  }

  Future<_DashboardData> _loadDashboardData() async {
    _dashboardSyncError = null;
    try {
      final results = await Future.wait<Object>([
        widget.customerApiClient.getBookings(),
        widget.customerApiClient.getAdminBarbers(),
      ]);
      final data = _DashboardData(
        bookings: results[0] as List<Booking>,
        barbers: results[1] as List<AdminBarber>,
      );
      _loadedDashboardData = data;
      return data;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Ringkasan operasional gagal dimuat. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  Future<void> _refreshDashboard() async {
    if (_isRefreshingDashboard) return;
    _isRefreshingDashboard = true;
    final future = _loadDashboardData();
    setState(() => _dashboardFuture = future);
    await future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    _isRefreshingDashboard = false;
  }

  Future<void> _refreshBookingsInBackground() async {
    final previousData = _loadedDashboardData;
    if (!_canPoll || _isRefreshingDashboard || previousData == null) {
      return;
    }
    _isRefreshingDashboard = true;
    try {
      final bookings = await widget.customerApiClient.getBookings();
      if (!mounted) return;
      final data = _DashboardData(
        bookings: bookings,
        barbers: previousData.barbers,
      );
      setState(() {
        _loadedDashboardData = data;
        _dashboardFuture = Future<_DashboardData>.value(data);
        _dashboardSyncError = null;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _dashboardSyncError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _dashboardSyncError =
            'Reservasi belum dapat disinkronkan. Periksa koneksi.',
      );
    } finally {
      _isRefreshingDashboard = false;
    }
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);
    try {
      await widget.authService.logout();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Dashboard Admin'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.deepNavy,
        automaticallyImplyLeading: false,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshDashboard,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.space20),
              children: [
                _WelcomePanel(fullName: widget.user.fullName),
                const SizedBox(height: AppSpacing.space24),
                _SectionHeading(
                  title: 'Ringkasan operasional',
                  subtitle: 'Data terbaru dari reservasi dan barber.',
                ),
                const SizedBox(height: AppSpacing.space12),
                FutureBuilder<_DashboardData>(
                  future: _dashboardFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done &&
                        !snapshot.hasData) {
                      return const _SummaryLoading();
                    }
                    if (snapshot.hasError) {
                      final message = snapshot.error is AuthException
                          ? (snapshot.error as AuthException).message
                          : 'Ringkasan operasional gagal dimuat.';
                      return _SummaryError(
                        message: message,
                        onRetry: _refreshDashboard,
                      );
                    }

                    final data = snapshot.requireData;
                    final summary = _DashboardSummary.fromData(
                      data,
                      DateTime.now(),
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SummaryGrid(summary: summary),
                        const SizedBox(height: AppSpacing.space12),
                        _PendingVerificationCard(
                          count: summary.pendingReservations,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => AdminBookingsScreen(
                                apiClient: widget.customerApiClient,
                                initialFilter: 'pending',
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                if (_dashboardSyncError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.space8),
                    child: Text(
                      _dashboardSyncError!,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.error),
                    ),
                  ),
                const SizedBox(height: AppSpacing.space24),
                _SectionHeading(
                  title: 'Pengelolaan',
                  subtitle: 'Pilih area operasional yang ingin dikelola.',
                ),
                const SizedBox(height: AppSpacing.space12),
                _AdminFeatureTile(
                  icon: Icons.event_note_outlined,
                  title: 'Reservasi',
                  description: 'Lihat reservasi dan konfirmasi pelanggan.',
                  status: 'Reservasi online dan walk-in',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminBookingsScreen(
                        apiClient: widget.customerApiClient,
                      ),
                    ),
                  ),
                ),
                _AdminFeatureTile(
                  icon: Icons.queue_outlined,
                  title: 'Antrean & pembayaran',
                  description:
                      'Kelola urutan antrean, layanan, dan pembayaran tunai.',
                  status: 'Walk-in, online, dan Smart ETA',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminBookingsScreen(
                        apiClient: widget.customerApiClient,
                      ),
                    ),
                  ),
                ),
                _AdminFeatureTile(
                  icon: Icons.content_cut_rounded,
                  title: 'Barber & layanan',
                  description: 'Kelola barber, jadwal mingguan, layanan, harga, dan durasi.',
                  status: 'Termasuk pengaturan layanan barber',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminCatalogScreen(
                        apiClient: widget.customerApiClient,
                      ),
                    ),
                  ),
                ),
                _AdminFeatureTile(
                  icon: Icons.photo_library_outlined,
                  title: 'Katalog gaya rambut',
                  description: 'Kelola referensi gaya rambut untuk pelanggan.',
                  status: 'Katalog dan rekomendasi customer',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdminHairstylesScreen(
                        apiClient: widget.customerApiClient,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.space12),
                AppButton(
                  label: 'Keluar',
                  variant: AppButtonVariant.outlined,
                  isLoading: _isLoggingOut,
                  onPressed: _isLoggingOut ? null : _logout,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardData {
  const _DashboardData({required this.bookings, required this.barbers});

  final List<Booking> bookings;
  final List<AdminBarber> barbers;
}

class _DashboardSummary {
  const _DashboardSummary({
    required this.reservationsToday,
    required this.waitingQueues,
    required this.servingCustomers,
    required this.availableBarbers,
    required this.unavailableBarbers,
    required this.pendingReservations,
  });

  factory _DashboardSummary.fromData(_DashboardData data, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final reservationsToday = data.bookings.where((booking) {
      final start = booking.startAt.toLocal();
      return start.year == today.year &&
          start.month == today.month &&
          start.day == today.day &&
          booking.status != 'cancelled' &&
          booking.status != 'no_show';
    }).length;
    final waitingQueues = data.bookings
        .where(
          (booking) =>
              booking.status == 'confirmed' && booking.queueNumber != null,
        )
        .length;
    final servingCustomers = data.bookings
        .where((booking) => booking.status == 'in_progress')
        .length;
    final availableBarbers = data.barbers
        .where((barber) => barber.isActive && barber.isAvailable)
        .length;

    return _DashboardSummary(
      reservationsToday: reservationsToday,
      waitingQueues: waitingQueues,
      servingCustomers: servingCustomers,
      availableBarbers: availableBarbers,
      unavailableBarbers: data.barbers.length - availableBarbers,
      pendingReservations: data.bookings
          .where((booking) => booking.status == 'pending')
          .length,
    );
  }

  final int reservationsToday;
  final int waitingQueues;
  final int servingCustomers;
  final int availableBarbers;
  final int unavailableBarbers;
  final int pendingReservations;
}

class _PendingVerificationCard extends StatelessWidget {
  const _PendingVerificationCard({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasPending = count > 0;
    return Card(
      color: hasPending ? AppColors.warningSurface : AppColors.surface,
      elevation: AppElevation.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(
          color: hasPending ? AppColors.warning : AppColors.border,
        ),
      ),
      child: InkWell(
        onTap: hasPending ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.space16),
          child: Row(
            children: [
              Icon(
                hasPending
                    ? Icons.mark_email_unread_outlined
                    : Icons.verified_outlined,
                color: hasPending ? AppColors.warning : AppColors.success,
                size: 24,
              ),
              const SizedBox(width: AppSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasPending
                          ? '$count reservasi menunggu konfirmasi'
                          : 'Tidak ada reservasi yang perlu diverifikasi',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    Text(
                      hasPending
                          ? 'Periksa detail dan konfirmasi reservasi pelanggan.'
                          : 'Semua reservasi baru sudah ditinjau.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (hasPending) ...[
                const SizedBox(width: AppSpacing.space8),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.deepNavy,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel({required this.fullName});

  final String fullName;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    const weekdays = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final dateLabel =
        '${weekdays[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.space20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.deepNavy, AppColors.oceanBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final identity = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.dashboard_customize_outlined,
                    size: 17,
                    color: AppColors.dustyBlue,
                  ),
                  const SizedBox(width: AppSpacing.space8),
                  Text(
                    'PANEL PENGELOLAAN',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.dustyBlue,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.space8),
              Text(
                'Selamat datang, $fullName',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.cloudWhite,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.space4),
              Text(
                'Pantau operasional barbershop dan aktivitas hari ini.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.cloudWhite),
              ),
            ],
          );
          final today = Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.space12,
              vertical: AppSpacing.space8,
            ),
            decoration: BoxDecoration(
              color: AppColors.cloudWhite.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadii.button),
              border: Border.all(color: AppColors.dustyBlue),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 18,
                  color: AppColors.cloudWhite,
                ),
                const SizedBox(width: AppSpacing.space8),
                Text(
                  dateLabel,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.cloudWhite,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );

          if (constraints.maxWidth >= 620) {
            return Row(
              children: [
                Expanded(child: identity),
                const SizedBox(width: AppSpacing.space16),
                today,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              identity,
              const SizedBox(height: AppSpacing.space16),
              today,
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: AppColors.deepNavy,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.space4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});

  final _DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 5
            : constraints.maxWidth >= 560
            ? 3
            : 2;
        return GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: AppSpacing.space12,
            mainAxisSpacing: AppSpacing.space12,
            childAspectRatio: columns == 2 ? 1.35 : 1.45,
          ),
          children: [
            _SummaryCard(
              icon: Icons.queue_outlined,
              label: 'Antrean aktif',
              value: summary.waitingQueues,
              accent: AppColors.warning,
              emphasized: true,
            ),
            _SummaryCard(
              icon: Icons.event_available_outlined,
              label: 'Reservasi hari ini',
              value: summary.reservationsToday,
              accent: AppColors.oceanBlue,
            ),
            _SummaryCard(
              icon: Icons.person_pin_circle_outlined,
              label: 'Dapat menerima reservasi',
              value: summary.availableBarbers,
              accent: AppColors.success,
            ),
            _SummaryCard(
              icon: Icons.content_cut_rounded,
              label: 'Sedang dilayani',
              value: summary.servingCustomers,
              accent: AppColors.information,
            ),
            _SummaryCard(
              icon: Icons.person_off_outlined,
              label: 'Tidak menerima reservasi',
              value: summary.unavailableBarbers,
              accent: AppColors.error,
            ),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final int value;
  final Color accent;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: emphasized ? AppColors.deepNavy : AppColors.surface,
      elevation: AppElevation.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(
          color: emphasized ? AppColors.oceanBlue : AppColors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: emphasized
                        ? AppColors.cloudWhite.withValues(alpha: 0.12)
                        : AppColors.softBlueGrey,
                    borderRadius: BorderRadius.circular(AppRadii.button),
                  ),
                  child: Icon(
                    icon,
                    color: emphasized ? AppColors.dustyBlue : accent,
                    size: 20,
                  ),
                ),
                const Spacer(),
                Text(
                  '$value',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: emphasized
                        ? AppColors.cloudWhite
                        : AppColors.deepNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.space8),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: emphasized
                    ? AppColors.cloudWhite
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryLoading extends StatelessWidget {
  const _SummaryLoading();

  @override
  Widget build(BuildContext context) {
    return const Card(
      color: AppColors.surface,
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.space24),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.oceanBlue),
        ),
      ),
    );
  }
}

class _SummaryError extends StatelessWidget {
  const _SummaryError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: AppSpacing.space8),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminFeatureTile extends StatelessWidget {
  const _AdminFeatureTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.surface,
      elevation: AppElevation.card,
      margin: const EdgeInsets.only(bottom: AppSpacing.space12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.space16),
          child: Row(
            children: [
              Container(
                width: AppSpacing.touchTarget,
                height: AppSpacing.touchTarget,
                decoration: BoxDecoration(
                  color: AppColors.softBlueGrey,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                ),
                child: Icon(icon, color: AppColors.deepNavy),
              ),
              const SizedBox(width: AppSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    Text(
                      description,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.space8),
                    AppStatusBadge(
                      label: status,
                      tone: AppStatusTone.information,
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.space8),
                const Icon(Icons.chevron_right, color: AppColors.oceanBlue),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
