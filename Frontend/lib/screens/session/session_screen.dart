import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/formatters/customer_formatters.dart';
import '../../core/routing/app_routes.dart';
import '../../models/auth_session.dart';
import '../../models/barber.dart';
import '../../models/booking.dart';
import '../../models/customer_queue.dart';
import '../../models/service_item.dart';
import '../../services/auth_exception.dart';
import '../../services/auth_service.dart';
import '../../services/customer_api_client.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../notifications/notifications_screen.dart';

class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.authService,
    required this.customerApiClient,
    required this.user,
  });

  final AuthService authService;
  final CustomerApiClient customerApiClient;
  final AuthenticatedUser user;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  late Future<_DashboardData> _dashboard;
  int _selectedIndex = 0;
  bool _isLoggingOut = false;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _dashboard = _loadDashboard();
  }

  Future<_DashboardData> _loadDashboard() async {
    try {
      final profile = widget.user;
      if (profile.role != 'customer') {
        throw const _CustomerRoleException();
      }

      final barbers = widget.customerApiClient.getAvailableBarbers();
      final services = widget.customerApiClient.getServices();
      final bookings = widget.customerApiClient.getBookings();
      final queues = widget.customerApiClient.getMyQueues();
      await Future.wait<void>([
        barbers.then<void>((_) {}),
        services.then<void>((_) {}),
        bookings.then<void>((_) {}),
        queues.then<void>((_) {}),
      ]);

      return _DashboardData(
        profile: profile,
        barbers: await barbers,
        services: await services,
        bookings: await bookings,
        queues: await queues,
      );
    } on InvalidAuthSessionException {
      await _redirectToLogin();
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

  Future<void> _logout() async {
    if (_isLoggingOut) {
      return;
    }
    setState(() {
      _isLoggingOut = true;
    });

    try {
      await widget.authService.logout();
      if (!mounted) {
        return;
      }
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  void _retry() {
    setState(() {
      _dashboard = _loadDashboard();
    });
  }

  String get _pageTitle {
    switch (_selectedIndex) {
      case 1:
        return 'Riwayat reservasi';
      case 2:
        return 'Akun';
      default:
        return 'CukurIn';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_pageTitle),
        backgroundColor: AppColors.pureWhite,
        actions: [
          IconButton(
            tooltip: 'Muat ulang data',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.coolGrey,
              foregroundColor: AppColors.midnightNavy,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _retry,
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: IconButton(
              tooltip: 'Notifikasi',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.coolGrey,
                foregroundColor: AppColors.midnightNavy,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.notifications_none_rounded),
              onPressed: _openNotifications,
            ),
          ),
        ],
      ),
      body: FutureBuilder<_DashboardData>(
        future: _dashboard,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    color: AppColors.midnightNavy,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Memuat informasi reservasi...',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.royalNavy),
                  ),
                ],
              ),
            );
          }
          if (snapshot.hasError) {
            return _buildError(snapshot.error);
          }
          final data = snapshot.data!;
          switch (_selectedIndex) {
            case 1:
              final hasActiveBooking = data.bookings.any(
                (booking) => _isActiveBooking(booking.status),
              );
              final hasAvailableBarber = data.barbers.any(
                (barber) => barber.isAvailable,
              );
              return _buildHistory(
                data.bookings,
                canCreateBooking: !hasActiveBooking && hasAvailableBarber,
              );
            case 2:
              return _buildAccount(data.profile);
            default:
              return _buildHome(data);
          }
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: AppColors.pureWhite,
        indicatorColor: AppColors.softBlueGrey,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Akun',
          ),
        ],
      ),
    );
  }

  Widget _buildError(Object? error) {
    final message = error is AuthException
        ? error.message
        : 'Data dashboard tidak dapat dimuat. Coba lagi.';
    final isWrongRole = error is _CustomerRoleException;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isWrongRole
                  ? Icons.person_off_outlined
                  : Icons.cloud_off_outlined,
              size: 40,
              color: AppColors.royalNavy,
            ),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            if (isWrongRole)
              AppButton(
                label: 'Keluar',
                variant: AppButtonVariant.outlined,
                isLoading: _isLoggingOut,
                onPressed: _isLoggingOut ? null : _logout,
              )
            else
              AppButton(label: 'Coba lagi', onPressed: _retry),
          ],
        ),
      ),
    );
  }

  Widget _buildHome(_DashboardData data) {
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    final activeBookings = data.bookings.where(
      (booking) => _isActiveBooking(booking.status),
    );
    final activeBooking = activeBookings.isEmpty ? null : activeBookings.first;
    final availableBarbers = data.barbers
        .where((barber) => barber.isAvailable)
        .toList(growable: false);
    final canCreateBooking =
        data.profile.role == 'customer' &&
        activeBooking == null &&
        availableBarbers.isNotEmpty;
    final activeQueues = activeBooking == null
        ? const <CustomerQueue>[]
        : data.queues
              .where(
                (item) =>
                    item.bookingId == activeBooking.id &&
                    _isActiveQueue(item.status),
              )
              .toList(growable: false);
    final queue = activeQueues.isEmpty ? null : activeQueues.first;

    final servicesPanel = _buildCatalogPanel(
      title: 'Layanan tersedia',
      icon: Icons.content_cut_rounded,
      emptyMessage: 'Belum ada layanan yang tersedia.',
      entries: data.services.take(3).toList(growable: false),
      builder: _buildServiceRow,
    );
    final barbersPanel = _buildCatalogPanel(
      title: 'Barber tersedia',
      icon: Icons.person_pin_circle_outlined,
      emptyMessage: 'Belum ada barber yang tersedia.',
      entries: availableBarbers.take(3).toList(growable: false),
      builder: _buildBarberRow,
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            isWide ? 32 : 20,
            20,
            isWide ? 32 : 20,
            32,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DASHBOARD PELANGGAN',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.oceanBlue,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Halo, ${data.profile.fullName.split(' ').first}',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: AppColors.midnightNavy,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Siap tampil lebih rapi hari ini?',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: AppColors.royalNavy),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.softBlueGrey,
                  foregroundColor: AppColors.midnightNavy,
                  child: Text(
                    customerInitials(data.profile.fullName),
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildActiveReservation(
              activeBooking,
              queue,
              canCreateBooking: canCreateBooking,
            ),
            const SizedBox(height: 28),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: servicesPanel),
                  const SizedBox(width: 20),
                  Expanded(child: barbersPanel),
                ],
              )
            else ...[
              servicesPanel,
              const SizedBox(height: 16),
              barbersPanel,
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActiveReservation(
    Booking? booking,
    CustomerQueue? queue, {
    required bool canCreateBooking,
  }) {
    if (booking == null) {
      return _reservationSurface(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _reservationIcon(Icons.event_available_rounded),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _reservationEyebrow('RESERVASI'),
                  const SizedBox(height: 5),
                  Text(
                    'Belum ada reservasi aktif',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.pureWhite,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    canCreateBooking
                        ? 'Pilih layanan dan barber untuk membuat reservasi.'
                        : 'Reservasi belum tersedia karena belum ada barber '
                              'yang aktif.',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.softBlueGrey),
                  ),
                  if (canCreateBooking) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: 190,
                      child: AppButton(
                        label: 'Buat Reservasi',
                        onPressed: _openBooking,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return _reservationSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _reservationEyebrow('RESERVASI AKTIF')),
              _StatusPill(
                label: customerStatusLabel(booking.status),
                backgroundColor: AppColors.pureWhite,
                foregroundColor: AppColors.midnightNavy,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            booking.barberName,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.pureWhite,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            children: [
              _reservationDetail(
                Icons.calendar_month_outlined,
                formatCustomerDateTime(booking.startAt),
              ),
              _reservationDetail(
                Icons.receipt_long_outlined,
                '${booking.bookingCode} · '
                '${formatCustomerCurrency(booking.totalPrice)}',
              ),
            ],
          ),
          if (queue != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.royalNavy,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.format_list_numbered_rounded,
                    color: AppColors.pureWhite,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Antrean ${queue.queueNumber} · '
                          '${customerStatusLabel(queue.status)}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppColors.pureWhite,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          queue.estimatedStartAt == null
                              ? 'Estimasi waktu belum tersedia.'
                              : 'Perkiraan mulai '
                                    '${formatCustomerDateTime(queue.estimatedStartAt!)}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.softBlueGrey),
                        ),
                        if (queue.estimatedEndAt != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Perkiraan selesai '
                            '${formatCustomerDateTime(queue.estimatedEndAt!)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.softBlueGrey),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.royalNavy,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppColors.softBlueGrey,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      booking.status == 'pending'
                          ? 'Nomor antrean dan estimasi waktu akan tampil '
                                'setelah reservasi dikonfirmasi.'
                          : 'Informasi antrean sedang disiapkan dan akan '
                                'tampil di sini.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.softBlueGrey),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _reservationSurface({required Widget child}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.midnightNavy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(padding: const EdgeInsets.all(22), child: child),
    );
  }

  Widget _reservationIcon(IconData icon) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.royalNavy,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: AppColors.pureWhite),
    );
  }

  Widget _reservationEyebrow(String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: AppColors.steelBlue,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
      ),
    );
  }

  Widget _reservationDetail(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.steelBlue),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.softBlueGrey,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCatalogPanel<T>({
    required String title,
    required IconData icon,
    required String emptyMessage,
    required List<T> entries,
    required Widget Function(T entry) builder,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.oceanBlue),
              const SizedBox(width: 9),
              _buildSectionHeading(title),
            ],
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            _EmptySection(message: emptyMessage)
          else
            ...entries.indexed.expand(
              (item) => [
                if (item.$1 > 0) const Divider(height: 1),
                builder(item.$2),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildServiceRow(ServiceItem service) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.coolGrey,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.content_cut_rounded,
              size: 19,
              color: AppColors.oceanBlue,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${service.durationMinutes} menit',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.royalNavy),
                ),
              ],
            ),
          ),
          Text(
            formatCustomerCurrency(service.price),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.midnightNavy,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarberRow(Barber barber) {
    final rating = barber.reviewCount == 0
        ? 'Belum ada ulasan'
        : '${barber.averageRating.toStringAsFixed(1)} '
              '(${barber.reviewCount} ulasan)';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: AppColors.softBlueGrey,
            foregroundColor: AppColors.midnightNavy,
            backgroundImage: barber.profilePhotoUrl == null
                ? null
                : NetworkImage(barber.profilePhotoUrl!),
            child: barber.profilePhotoUrl == null
                ? Text(customerInitials(barber.fullName))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  barber.fullName,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${barber.experienceYears} tahun pengalaman',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.royalNavy),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Icon(
                Icons.star_rounded,
                size: 17,
                color: AppColors.oceanBlue,
              ),
              Text(
                rating,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.royalNavy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistory(
    List<Booking> bookings, {
    required bool canCreateBooking,
  }) {
    if (bookings.isEmpty) {
      return _EmptyPage(
        icon: Icons.event_note_outlined,
        message: 'Riwayat reservasi Anda akan tampil di sini.',
        actionLabel: canCreateBooking ? 'Buat Reservasi' : null,
        onAction: canCreateBooking ? _openBooking : null,
      );
    }
    final sortedBookings = [...bookings]
      ..sort((first, second) => second.startAt.compareTo(first.startAt));
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: sortedBookings.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final booking = sortedBookings[index];
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      booking.barberName,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  _StatusPill(label: customerStatusLabel(booking.status)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    size: 17,
                    color: AppColors.oceanBlue,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(formatCustomerDateTime(booking.startAt)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${booking.bookingCode} · ${formatCustomerCurrency(booking.totalPrice)}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.royalNavy),
              ),
              const SizedBox(height: 3),
              Text(
                booking.itemCount == 1
                    ? '1 layanan'
                    : '${booking.itemCount} layanan',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.royalNavy),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAccount(AuthenticatedUser profile) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.midnightNavy,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.royalNavy,
                  foregroundColor: AppColors.pureWhite,
                  child: Text(
                    customerInitials(profile.fullName),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.pureWhite,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AKUN PELANGGAN',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.steelBlue,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        profile.fullName,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: AppColors.pureWhite,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProfileDetail(
                icon: Icons.email_outlined,
                label: 'Email',
                value: profile.email,
              ),
              const SizedBox(height: 16),
              _ProfileDetail(
                icon: Icons.phone_outlined,
                label: 'Nomor telepon',
                value: profile.phoneNumber,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppButton(
          label: 'Keluar',
          variant: AppButtonVariant.outlined,
          isLoading: _isLoggingOut,
          onPressed: _isLoggingOut ? null : _logout,
        ),
      ],
    );
  }

  Widget _buildSectionHeading(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: AppColors.midnightNavy,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          authService: widget.authService,
          customerApiClient: widget.customerApiClient,
        ),
      ),
    );
  }

  void _openBooking() {
    Navigator.of(context).pushNamed(AppRoutes.booking);
  }

  bool _isActiveBooking(String status) =>
      const {'pending', 'confirmed', 'in_progress'}.contains(status);

  bool _isActiveQueue(String status) =>
      const {'waiting', 'called', 'serving'}.contains(status);
}

class _DashboardData {
  const _DashboardData({
    required this.profile,
    required this.barbers,
    required this.services,
    required this.bookings,
    required this.queues,
  });

  final AuthenticatedUser profile;
  final List<Barber> barbers;
  final List<ServiceItem> services;
  final List<Booking> bookings;
  final List<CustomerQueue> queues;
}

class _CustomerRoleException extends AuthException {
  const _CustomerRoleException()
    : super('Dashboard ini hanya tersedia untuk akun pelanggan.');
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: AppColors.royalNavy),
      ),
    );
  }
}

class _EmptyPage extends StatelessWidget {
  const _EmptyPage({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: AppColors.steelBlue),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.royalNavy),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: 220,
                child: AppButton(label: actionLabel!, onPressed: onAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    this.backgroundColor = AppColors.softBlueGrey,
    this.foregroundColor = AppColors.midnightNavy,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: foregroundColor, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _ProfileDetail extends StatelessWidget {
  const _ProfileDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.oceanBlue),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.royalNavy),
              ),
              const SizedBox(height: 3),
              Text(value, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
