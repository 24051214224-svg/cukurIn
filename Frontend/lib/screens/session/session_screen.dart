import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/constants/app_colors.dart';
import '../../core/formatters/customer_formatters.dart';
import '../../core/routing/app_route_observer.dart';
import '../../core/routing/app_routes.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../models/customer_notification.dart';
import '../../models/hairstyle.dart';
import '../../widgets/app_status_badge.dart';
import '../../models/auth_session.dart';
import '../../models/barber.dart';
import '../../models/barber_schedule.dart';
import '../../models/barber_status.dart';
import '../../models/booking.dart';
import '../../models/customer_queue.dart';
import '../../models/service_item.dart';
import '../hairstyles/hairstyle_catalog_screen.dart';
import '../../services/auth_exception.dart';
import '../../services/auth_service.dart';
import '../../services/customer_api_client.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/customer_service_carousel.dart';
import '../../widgets/hairstyle_photo.dart';
import '../notifications/notifications_screen.dart';
import 'customer_booking_details_sheet.dart';
import 'loyalty_history_screen.dart';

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

class _SessionScreenState extends State<SessionScreen>
    with WidgetsBindingObserver, RouteAware {
  late Future<_DashboardData> _dashboard;
  late Future<List<Hairstyle>> _hairstyles;
  late Future<int> _loyaltyBalance;
  late Future<List<CustomerNotification>> _notifications;
  int _selectedIndex = 0;
  bool _isLoggingOut = false;
  bool _isRefreshingQueues = false;
  bool _isRefreshingBarberStatuses = false;
  bool _isRefreshingBookings = false;
  bool _isDashboardReady = false;
  bool _isRouteActive = true;
  bool _isAppResumed = true;
  bool _isServiceCarouselVisible = false;
  bool _redirectScheduled = false;
  ModalRoute<dynamic>? _observedRoute;
  Timer? _bookingStatusRefreshTimer;
  Timer? _queueRefreshTimer;
  List<CustomerQueue>? _refreshedQueues;
  List<Booking>? _refreshedBookings;
  List<BarberStatus>? _refreshedBarberStatuses;
  String? _bookingRefreshError;
  String? _queueRefreshError;
  String? _barberStatusRefreshError;
  final Map<String, Future<_BarberScheduleInfo>> _barberScheduleRequests = {};
  final ScrollController _homeScrollController = ScrollController();
  final GlobalKey _serviceCarouselKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dashboard = _loadDashboard();
    _loadDashboardExtras();
    _homeScrollController.addListener(_updateServiceCarouselVisibility);
    _bookingStatusRefreshTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refreshBookings(),
    );
    _queueRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _refreshQueues();
      _refreshBarberStatuses();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateServiceCarouselVisibility();
    });
  }

  void _loadDashboardExtras() {
    _hairstyles = widget.customerApiClient.getHairstyles();
    _loyaltyBalance = widget.customerApiClient.getLoyaltyBalance();
    _notifications = widget.customerApiClient.getNotifications();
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
    if (!_isRouteActive && mounted) {
      setState(() => _isRouteActive = true);
    } else {
      _isRouteActive = true;
    }
    _updateServiceCarouselVisibility();
  }

  @override
  void didPushNext() {
    if (_isRouteActive && mounted) {
      setState(() => _isRouteActive = false);
    } else {
      _isRouteActive = false;
    }
    _updateServiceCarouselVisibility();
  }

  @override
  void didPopNext() {
    if (!_isRouteActive && mounted) {
      setState(() => _isRouteActive = true);
    } else {
      _isRouteActive = true;
    }
    _refreshNotifications();
    _refreshVisibleCustomerData();
    _updateServiceCarouselVisibility();
  }

  @override
  void didPop() {
    _isRouteActive = false;
    _updateServiceCarouselVisibility();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isResumed = state == AppLifecycleState.resumed;
    if (_isAppResumed != isResumed && mounted) {
      setState(() => _isAppResumed = isResumed);
    } else {
      _isAppResumed = isResumed;
    }
    if (_isAppResumed) {
      _refreshVisibleCustomerData();
    }
    _updateServiceCarouselVisibility();
  }

  void _updateServiceCarouselVisibility() {
    if (!mounted || !_homeScrollController.hasClients) return;
    final renderObject = _serviceCarouselKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final viewport = RenderAbstractViewport.of(renderObject);
    final top =
        viewport.getOffsetToReveal(renderObject, 0).offset -
        _homeScrollController.offset;
    final isVisible =
        top < _homeScrollController.position.viewportDimension &&
        top + renderObject.size.height > 0;
    if (isVisible != _isServiceCarouselVisible) {
      setState(() => _isServiceCarouselVisible = isVisible);
    }
  }

  bool get _canPoll =>
      mounted &&
      _isDashboardReady &&
      _isRouteActive &&
      _isAppResumed &&
      _selectedIndex != 2;

  void _refreshVisibleCustomerData() {
    if (!_canPoll) return;
    _refreshBookings();
    _refreshQueues();
    _refreshBarberStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appRouteObserver.unsubscribe(this);
    _bookingStatusRefreshTimer?.cancel();
    _queueRefreshTimer?.cancel();
    _homeScrollController
      ..removeListener(_updateServiceCarouselVisibility)
      ..dispose();
    super.dispose();
  }

  Future<void> _refreshBookings() async {
    if (!_canPoll || _isRefreshingBookings) return;
    _isRefreshingBookings = true;
    try {
      final bookings = await widget.customerApiClient.getBookings();
      if (!mounted) return;
      setState(() {
        _refreshedBookings = bookings;
        _bookingRefreshError = null;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _bookingRefreshError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _bookingRefreshError =
            'Informasi reservasi belum dapat diperbarui.',
      );
    } finally {
      _isRefreshingBookings = false;
    }
  }

  Future<void> _refreshQueues() async {
    if (!_canPoll || _isRefreshingQueues) return;
    _isRefreshingQueues = true;
    try {
      final queues = await widget.customerApiClient.getMyQueues();
      if (!mounted) return;
      setState(() {
        _refreshedQueues = queues;
        _queueRefreshError = null;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _queueRefreshError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _queueRefreshError = 'Informasi antrean belum dapat diperbarui.',
      );
    } finally {
      _isRefreshingQueues = false;
    }
  }

  Future<void> _refreshBarberStatuses() async {
    if (!_canPoll || _isRefreshingBarberStatuses) return;
    _isRefreshingBarberStatuses = true;
    try {
      final statuses = await widget.customerApiClient.getBarberStatuses();
      if (!mounted) return;
      setState(() {
        _refreshedBarberStatuses = statuses;
        _barberStatusRefreshError = null;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _barberStatusRefreshError = error.message);
    } finally {
      _isRefreshingBarberStatuses = false;
    }
  }

  void _refreshNotifications() {
    if (!mounted) return;
    setState(() {
      _notifications = widget.customerApiClient.getNotifications();
    });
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
      final barberStatuses = _loadBarberStatuses();
      await Future.wait<void>([
        barbers.then<void>((_) {}),
        services.then<void>((_) {}),
        bookings.then<void>((_) {}),
        queues.then<void>((_) {}),
        barberStatuses.then<void>((_) {}),
      ]);

      final barberStatusResult = await barberStatuses;

      _isDashboardReady = true;
      return _DashboardData(
        profile: profile,
        barbers: await barbers,
        services: await services,
        bookings: await bookings,
        queues: await queues,
        barberStatuses: barberStatusResult.statuses,
        barberStatusError: barberStatusResult.error,
      );
    } on InvalidAuthSessionException {
      await _redirectToLogin();
      rethrow;
    }
  }

  Future<_BarberStatusLoadResult> _loadBarberStatuses() async {
    try {
      return _BarberStatusLoadResult(
        statuses: await widget.customerApiClient.getBarberStatuses(),
      );
    } on InvalidAuthSessionException {
      rethrow;
    } on AuthException catch (error) {
      return _BarberStatusLoadResult(error: error.message);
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
      _isDashboardReady = false;
      _bookingRefreshError = null;
      _queueRefreshError = null;
      _barberScheduleRequests.clear();
      _refreshedBarberStatuses = null;
      _barberStatusRefreshError = null;
      _loadDashboardExtras();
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
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const DrawerHeader(
                decoration: BoxDecoration(color: AppColors.midnightNavy),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    'CukurIn',
                    style: TextStyle(
                      color: AppColors.pureWhite,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.content_cut_rounded),
                title: const Text('Referensi gaya rambut'),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pushNamed(AppRoutes.hairstyles);
                },
              ),
            ],
          ),
        ),
      ),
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
          final displayData =
              _refreshedQueues == null &&
                  _refreshedBookings == null &&
                  _refreshedBarberStatuses == null &&
                  _barberStatusRefreshError == null
              ? data
              : data.withLiveStatus(
                  _refreshedBookings ?? data.bookings,
                  _refreshedQueues ?? data.queues,
                  _refreshedBarberStatuses ?? data.barberStatuses,
                  _refreshedBarberStatuses != null
                      ? _barberStatusRefreshError
                      : _barberStatusRefreshError ?? data.barberStatusError,
                );
          switch (_selectedIndex) {
            case 1:
              final hasActiveBooking = displayData.bookings.any(
                (booking) => _isActiveBooking(booking.status),
              );
              final hasAvailableBarber = displayData.barbers.any(
                (barber) => barber.isAvailable,
              );
              return _buildHistory(
                displayData.bookings,
                canCreateBooking: !hasActiveBooking && hasAvailableBarber,
              );
            case 2:
              return _buildAccount(displayData.profile);
            default:
              return _buildHome(displayData);
          }
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        backgroundColor: AppColors.pureWhite,
        indicatorColor: AppColors.softBlueGrey,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (index) {
          final returningToReservations = _selectedIndex == 2 && index != 2;
          setState(() {
            _selectedIndex = index;
          });
          if (returningToReservations) {
            _refreshVisibleCustomerData();
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _updateServiceCarouselVisibility();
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
    final barberStatusesById = {
      for (final status in data.barberStatuses) status.id: status,
    };

    final servicesPanel = _buildServicesSection(data.services);
    final barbersPanel = _buildBarberPanel(
      availableBarbers.take(3).toList(growable: false),
      canCreateBooking: canCreateBooking,
      barberStatuses: barberStatusesById,
      barberStatusError: data.barberStatusError,
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          controller: _homeScrollController,
          padding: EdgeInsets.fromLTRB(
            isWide ? 32 : 20,
            20,
            isWide ? 32 : 20,
            32,
          ),
          children: [
            _buildCustomerWelcome(
              data.profile,
              canCreateBooking: canCreateBooking,
              hasActiveBooking: activeBooking != null,
            ),
            const SizedBox(height: 24),
            _buildActiveReservation(
              activeBooking,
              queue,
              canCreateBooking: canCreateBooking,
              queueRefreshError: _bookingRefreshError ?? _queueRefreshError,
            ),
            const SizedBox(height: 20),
            _buildCustomerShortcuts(),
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
            const SizedBox(height: 28),
            _buildHairstyleInspiration(),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerWelcome(
    AuthenticatedUser profile, {
    required bool canCreateBooking,
    required bool hasActiveBooking,
  }) {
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.cloudWhite,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(
                    color: AppColors.dustyBlue,
                    width: AppBorders.thin,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  customerInitials(profile.fullName),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.deepNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SELAMAT DATANG KEMBALI',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.dustyBlue,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    Text(
                      'Halo, ${profile.fullName.split(' ').first}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.cloudWhite,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.space8),
              const Icon(
                Icons.content_cut_rounded,
                color: AppColors.dustyBlue,
                size: 26,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space16),
          Text(
            'Temukan layanan yang cocok dan pilih waktu reservasi Anda.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.cloudWhite),
          ),
          const SizedBox(height: AppSpacing.space8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: canCreateBooking
                  ? _openBooking
                  : hasActiveBooking
                  ? () => setState(() => _selectedIndex = 1)
                  : null,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.cloudWhite,
                minimumSize: const Size(44, 44),
              ),
              icon: Icon(
                hasActiveBooking
                    ? Icons.event_note_rounded
                    : Icons.arrow_forward_rounded,
              ),
              label: Text(
                canCreateBooking
                    ? 'Reservasi Sekarang'
                    : hasActiveBooking
                    ? 'Lihat Reservasi'
                    : 'Reservasi belum tersedia',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveReservation(
    Booking? booking,
    CustomerQueue? queue, {
    required bool canCreateBooking,
    required String? queueRefreshError,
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
          Wrap(
            spacing: AppSpacing.space8,
            runSpacing: AppSpacing.space8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _reservationEyebrow('RESERVASI AKTIF'),
              AppStatusBadge.forStatus(
                status: booking.status,
                label: customerStatusLabel(booking.status),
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
          const SizedBox(height: AppSpacing.space8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openBookingDetails(booking.id),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.cloudWhite,
                minimumSize: const Size(44, 44),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Lihat detail reservasi'),
            ),
          ),
          if (queueRefreshError != null) ...[
            const SizedBox(height: 8),
            Text(
              queueRefreshError,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.softBlueGrey),
            ),
          ],
          if (booking.status == 'confirmed') ...[
            const SizedBox(height: 12),
            Text(
              'Lakukan check-in paling lambat 10 menit setelah waktu reservasi. '
              'Setelah itu reservasi dapat ditandai tidak hadir.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.softBlueGrey),
            ),
          ],
          if (queue != null) ...[
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.space16),
              decoration: BoxDecoration(
                color: AppColors.cloudWhite.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: AppColors.dustyBlue),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.space8,
                    runSpacing: AppSpacing.space8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(
                        Icons.format_list_numbered_rounded,
                        color: AppColors.dustyBlue,
                      ),
                      Text(
                        'Antrean ${queue.queueNumber} · '
                        '${customerStatusLabel(queue.status)}',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: AppColors.cloudWhite,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.space12),
                  if (queue.status == 'serving') ...[
                    Text(
                      'Barber sedang melayani Anda',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.cloudWhite,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    Text(
                      'Durasi pelayanan dapat berubah sesuai kondisi layanan.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.cloudWhite),
                    ),
                  ] else ...[
                    Text(
                      'Perkiraan mulai',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.dustyBlue,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    Text(
                      queue.estimatedStartAt == null
                          ? 'Waktu belum dapat dipastikan'
                          : 'Sekitar '
                                '${formatCustomerDateTime(queue.estimatedStartAt!)}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.cloudWhite,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (queue.estimatedEndAt != null) ...[
                      const SizedBox(height: AppSpacing.space8),
                      Text(
                        'Perkiraan selesai '
                        '${formatCustomerDateTime(queue.estimatedEndAt!)}',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.cloudWhite),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.space8),
                    Text(
                      queue.estimatedStartAt == null
                          ? 'Estimasi sedang berubah karena barber masih melayani pelanggan sebelumnya.'
                          : 'Estimasi dapat berubah sesuai durasi layanan aktual.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.dustyBlue),
                    ),
                  ],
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
                          ? 'Nomor antrean dan estimasi waktu akan tampil setelah reservasi dikonfirmasi.'
                          : booking.status == 'awaiting_payment'
                          ? 'Layanan telah selesai. Pembayaran tunai menunggu konfirmasi admin. Pembayaran digital belum tersedia.'
                          : 'Informasi antrean sedang disiapkan dan akan tampil di sini.',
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
        gradient: const LinearGradient(
          colors: [AppColors.deepNavy, AppColors.oceanBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space20),
        child: child,
      ),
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

  Widget _buildServicesSection(List<ServiceItem> services) {
    return KeyedSubtree(
      key: _serviceCarouselKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.content_cut_rounded,
                size: 20,
                color: AppColors.oceanBlue,
              ),
              const SizedBox(width: AppSpacing.space8),
              Expanded(child: _buildSectionHeading('Layanan tersedia')),
              TextButton(
                onPressed: _openBooking,
                child: const Text('Reservasi'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.space4),
          Text(
            'Pilih layanan saat memulai reservasi.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.space12),
          if (services.isEmpty)
            const AppCard(
              child: _EmptySection(message: 'Belum ada layanan yang tersedia.'),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final viewportFraction = constraints.maxWidth >= 680
                    ? 0.48
                    : constraints.maxWidth >= 480
                    ? 0.64
                    : 0.82;
                return CustomerServiceCarousel(
                  services: services,
                  viewportFraction: viewportFraction,
                  isAutoScrollActive:
                      _selectedIndex == 0 &&
                      _isRouteActive &&
                      _isAppResumed &&
                      _isServiceCarouselVisible,
                  onBook: _openBooking,
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCustomerShortcuts() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 520;
        final cardWidth = isCompact
            ? constraints.maxWidth
            : (constraints.maxWidth - AppSpacing.space12) / 2;
        return Wrap(
          spacing: AppSpacing.space12,
          runSpacing: AppSpacing.space12,
          children: [
            SizedBox(width: cardWidth, child: _buildLoyaltyShortcut()),
            SizedBox(width: cardWidth, child: _buildNotificationShortcut()),
          ],
        );
      },
    );
  }

  Widget _buildLoyaltyShortcut() {
    return FutureBuilder<int>(
      future: _loyaltyBalance,
      builder: (context, snapshot) {
        final hasBalance = snapshot.hasData && !snapshot.hasError;
        return AppCard(
          onTap: hasBalance ? () => _openLoyaltyHistory(snapshot.data!) : null,
          child: Row(
            children: [
              _shortcutIcon(Icons.stars_rounded, AppColors.warningSurface),
              const SizedBox(width: AppSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Poin member',
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    if (snapshot.connectionState != ConnectionState.done)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else if (snapshot.hasError)
                      Text(
                        'Saldo belum tersedia',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.error),
                      )
                    else
                      Text(
                        '${snapshot.data} poin',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: AppColors.deepNavy,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                  ],
                ),
              ),
              if (hasBalance)
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.oceanBlue,
                )
              else if (snapshot.hasError)
                IconButton(
                  tooltip: 'Muat ulang saldo poin',
                  onPressed: () {
                    setState(() {
                      _loyaltyBalance = widget.customerApiClient
                          .getLoyaltyBalance();
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNotificationShortcut() {
    return FutureBuilder<List<CustomerNotification>>(
      future: _notifications,
      builder: (context, snapshot) {
        final notifications = snapshot.data;
        final unreadCount = notifications
            ?.where((notification) => !notification.isRead)
            .length;
        return AppCard(
          onTap: _openNotifications,
          child: Row(
            children: [
              _shortcutIcon(
                Icons.notifications_active_outlined,
                AppColors.informationSurface,
              ),
              const SizedBox(width: AppSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notifikasi',
                      style: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    if (snapshot.connectionState != ConnectionState.done)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else if (snapshot.hasError)
                      Text(
                        'Belum dapat dimuat',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.error),
                      )
                    else
                      Text(
                        unreadCount == 0
                            ? 'Semua notifikasi terbaru telah dibaca'
                            : '$unreadCount belum dibaca dari '
                                  '${notifications!.length} terbaru',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: AppColors.deepNavy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              if (snapshot.hasError)
                IconButton(
                  tooltip: 'Muat ulang notifikasi',
                  onPressed: _refreshNotifications,
                  icon: const Icon(Icons.refresh_rounded),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.oceanBlue,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _shortcutIcon(IconData icon, Color background) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.button),
      ),
      child: Icon(icon, color: AppColors.deepNavy),
    );
  }

  Widget _buildHairstyleInspiration() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.auto_awesome_outlined,
              size: 20,
              color: AppColors.oceanBlue,
            ),
            const SizedBox(width: AppSpacing.space8),
            Expanded(child: _buildSectionHeading('Inspirasi gaya rambut')),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.hairstyles),
              child: const Text('Lihat semua'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space12),
        FutureBuilder<List<Hairstyle>>(
          future: _hairstyles,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppCard(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.space20),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.oceanBlue,
                    ),
                  ),
                ),
              );
            }
            if (snapshot.hasError) {
              return AppCard(
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('Katalog gaya rambut belum dapat dimuat.'),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _hairstyles = widget.customerApiClient
                              .getHairstyles();
                        });
                      },
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              );
            }

            final hairstyles = snapshot.data!;
            if (hairstyles.isEmpty) {
              return AppCard(
                child: Row(
                  children: [
                    const Expanded(
                      child: _EmptySection(
                        message: 'Belum ada gaya rambut di katalog.',
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.of(context).pushNamed(AppRoutes.hairstyles),
                      child: const Text('Buka katalog'),
                    ),
                  ],
                ),
              );
            }

            final preview = hairstyles.take(8).toList(growable: false);
            return SizedBox(
              height: 252,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: preview.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.space12),
                itemBuilder: (context, index) {
                  final hairstyle = preview[index];
                  return SizedBox(
                    width: 188,
                    child: AppCard(
                      padding: EdgeInsets.zero,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              HairstyleDetailScreen(hairstyle: hairstyle),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(AppRadii.card),
                            ),
                            child: HairstylePhoto(
                              imageUrl: hairstyle.imageUrl,
                              hairstyleName: hairstyle.name,
                              height: 142,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.space12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hairstyle.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: AppColors.deepNavy,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: AppSpacing.space4),
                                Text(
                                  hairstyle.description?.trim().isNotEmpty ==
                                          true
                                      ? hairstyle.description!
                                      : 'Deskripsi belum tersedia.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBarberPanel(
    List<Barber> barbers, {
    required bool canCreateBooking,
    required Map<String, BarberStatus> barberStatuses,
    required String? barberStatusError,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.person_pin_circle_outlined,
              size: 20,
              color: AppColors.oceanBlue,
            ),
            const SizedBox(width: 9),
            _buildSectionHeading('Barber tersedia'),
          ],
        ),
        const SizedBox(height: 12),
        if (barbers.isEmpty)
          const AppCard(
            child: _EmptySection(message: 'Belum ada barber yang tersedia.'),
          )
        else
          ...barbers.map(
            (barber) => _buildBarberCard(
              barber,
              canCreateBooking: canCreateBooking,
              barberStatus: barberStatuses[barber.id],
              barberStatusError: barberStatusError,
            ),
          ),
      ],
    );
  }

  Widget _buildBarberCard(
    Barber barber, {
    required bool canCreateBooking,
    required BarberStatus? barberStatus,
    required String? barberStatusError,
  }) {
    final rating = barber.reviewCount == 0
        ? 'Belum ada ulasan'
        : '${barber.averageRating.toStringAsFixed(1)} '
              '(${barber.reviewCount} ulasan)';
    final scheduleFuture = _barberScheduleRequests.putIfAbsent(
      barber.id,
      () => _loadBarberScheduleInfo(barber),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FutureBuilder<_BarberScheduleInfo>(
        future: scheduleFuture,
        builder: (context, snapshot) {
          final scheduleInfo = snapshot.data;
          final schedule = scheduleInfo?.schedule;
          final presence = barberStatus == null
              ? null
              : _barberPresence(barberStatus);
          final scheduleError = snapshot.error;

          return AppCard(
            padding: const EdgeInsets.all(AppSpacing.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 29,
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: AppColors.deepNavy,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: AppSpacing.space4),
                          Wrap(
                            spacing: AppSpacing.space8,
                            runSpacing: AppSpacing.space4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              AppStatusBadge(
                                label:
                                    '${barber.experienceYears} tahun pengalaman',
                                tone: AppStatusTone.neutral,
                              ),
                              Wrap(
                                spacing: AppSpacing.space4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 16,
                                    color: AppColors.oceanBlue,
                                  ),
                                  Text(
                                    rating,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (barber.bio?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.space12),
                  Text(
                    barber.bio!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: AppSpacing.space12),
                if (presence != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.space12),
                    decoration: BoxDecoration(
                      color: AppColors.warmIvory,
                      borderRadius: BorderRadius.circular(AppRadii.button),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.circle,
                              size: 9,
                              color: AppColors.oceanBlue,
                            ),
                            const SizedBox(width: AppSpacing.space8),
                            Expanded(
                              child: Text(
                                'Status barber',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                            AppStatusBadge(
                              label: presence.status.label,
                              tone: presence.status.tone,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.space8),
                        Text(
                          'Jam kerja hari ini: ${presence.hours}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.deepNavy),
                        ),
                      ],
                    ),
                  ),
                  if (barberStatusError != null) ...[
                    const SizedBox(height: AppSpacing.space8),
                    Text(
                      'Status belum berhasil diperbarui: $barberStatusError',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.error),
                    ),
                  ],
                  if (presence.isServing) ...[
                    const SizedBox(height: AppSpacing.space8),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.space12),
                      decoration: BoxDecoration(
                        color: AppColors.informationSurface,
                        borderRadius: BorderRadius.circular(AppRadii.button),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.schedule_outlined,
                            color: AppColors.information,
                            size: 18,
                          ),
                          const SizedBox(width: AppSpacing.space8),
                          Expanded(
                            child: Text(
                              presence.estimatedServiceEndAt == null ||
                                      !presence.estimateIsApproximate
                                  ? 'Waktu pelayanan dapat berubah; estimasi selesai belum pasti.'
                                  : 'Perkiraan layanan selesai sekitar '
                                        '${formatCustomerDateTime(presence.estimatedServiceEndAt!)}. '
                                        'Waktu dapat berubah.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.information),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ] else if (barberStatusError != null) ...[
                  Text(
                    barberStatusError,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.error),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      _refreshBarberStatuses();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ] else ...[
                  Text(
                    'Status barber belum tersedia.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                if (schedule == null && snapshot.hasError) ...[
                  const SizedBox(height: 6),
                  Text(
                    scheduleError is AuthException
                        ? scheduleError.message
                        : 'Jadwal lengkap barber tidak dapat dimuat.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final reserveButton = AppButton(
                      label: 'Reservasi',
                      fullWidth: true,
                      onPressed: canCreateBooking && barber.isAvailable
                          ? () => _openBooking(barberId: barber.id)
                          : null,
                    );
                    final scheduleButton = OutlinedButton.icon(
                      onPressed: schedule == null
                          ? null
                          : () => _showBarberSchedule(barber, schedule),
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: const Text('Jadwal lengkap'),
                    );
                    if (constraints.maxWidth >= 420) {
                      return Row(
                        children: [
                          Expanded(child: reserveButton),
                          const SizedBox(width: AppSpacing.space8),
                          Expanded(
                            child: SizedBox(
                              height: AppSpacing.controlHeight,
                              child: scheduleButton,
                            ),
                          ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        reserveButton,
                        const SizedBox(height: AppSpacing.space8),
                        SizedBox(
                          height: AppSpacing.controlHeight,
                          child: scheduleButton,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<_BarberScheduleInfo> _loadBarberScheduleInfo(Barber barber) async {
    final schedule = await widget.customerApiClient.getBarberSchedules(
      barber.id,
    );
    return _BarberScheduleInfo(schedule: schedule);
  }

  _BarberPresence _barberPresence(BarberStatus barberStatus) {
    final hours = barberStatus.todaySchedule.isEmpty
        ? 'Tidak ada jadwal kerja'
        : barberStatus.todaySchedule
              .map(
                (period) =>
                    '${_formatScheduleTime(period.startTime)}–'
                    '${_formatScheduleTime(period.endTime)}',
              )
              .join(', ');

    return _BarberPresence(
      status: switch (barberStatus.status) {
        BarberStatusCode.available => _BarberStatus.available,
        BarberStatusCode.serving => _BarberStatus.serving,
        BarberStatusCode.notStarted => _BarberStatus.notStarted,
        BarberStatusCode.breakTime => _BarberStatus.breakTime,
        BarberStatusCode.off =>
          barberStatus.todaySchedule.isEmpty
              ? _BarberStatus.off
              : _BarberStatus.afterHours,
        BarberStatusCode.unavailable => _BarberStatus.unavailable,
      },
      hours: hours,
      estimatedServiceEndAt: barberStatus.estimatedServiceEndAt,
      estimateIsApproximate: barberStatus.estimateIsApproximate,
    );
  }

  void _showBarberSchedule(Barber barber, BarberWeeklySchedule schedule) {
    const weekdays = [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
    ];

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Jadwal ${barber.fullName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            for (var day = 0; day < weekdays.length; day++) ...[
              if (day > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: Text(
                        weekdays[day],
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _scheduleHoursForDay(schedule, day),
                        textAlign: TextAlign.end,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _scheduleHoursForDay(BarberWeeklySchedule schedule, int day) {
    if (!schedule.barberIsAvailable) {
      return 'Libur';
    }
    final daySchedules =
        schedule.schedules
            .where((item) => item.dayOfWeek == day && item.isAvailable)
            .toList()
          ..sort(
            (first, second) =>
                first.startMinuteOfDay.compareTo(second.startMinuteOfDay),
          );
    if (daySchedules.isEmpty) {
      return 'Libur';
    }
    return daySchedules
        .map(
          (item) =>
              '${_formatScheduleTime(item.startTime)}–'
              '${_formatScheduleTime(item.endTime)}',
        )
        .join(', ');
  }

  String _formatScheduleTime(String value) {
    final parts = value.split(':');
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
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
                  AppStatusBadge.forStatus(
                    status: booking.status,
                    label: customerStatusLabel(booking.status),
                  ),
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

  void _openLoyaltyHistory(int balance) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LoyaltyHistoryScreen(
          apiClient: widget.customerApiClient,
          balance: balance,
        ),
      ),
    );
  }

  void _openBookingDetails(String bookingId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.dialog),
        ),
      ),
      builder: (_) => CustomerBookingDetailsSheet(
        apiClient: widget.customerApiClient,
        bookingId: bookingId,
      ),
    );
  }

  void _openBooking({String? barberId}) {
    Navigator.of(context).pushNamed(AppRoutes.booking, arguments: barberId);
  }

  bool _isActiveBooking(String status) => const {
    'pending',
    'confirmed',
    'in_progress',
    'awaiting_payment',
  }.contains(status);

  bool _isActiveQueue(String status) =>
      const {'waiting', 'called', 'serving'}.contains(status);
}

enum _BarberStatus {
  available('Tersedia', AppStatusTone.success),
  serving('Sedang Melayani', AppStatusTone.information),
  notStarted('Belum Mulai', AppStatusTone.warning),
  breakTime('Istirahat', AppStatusTone.warning),
  off('Libur', AppStatusTone.neutral),
  afterHours('Jam Kerja Selesai', AppStatusTone.neutral),
  unavailable('Tidak Tersedia', AppStatusTone.error);

  const _BarberStatus(this.label, this.tone);

  final String label;
  final AppStatusTone tone;
}

class _BarberScheduleInfo {
  const _BarberScheduleInfo({required this.schedule});

  final BarberWeeklySchedule schedule;
}

class _BarberPresence {
  const _BarberPresence({
    required this.status,
    required this.hours,
    this.estimatedServiceEndAt,
    required this.estimateIsApproximate,
  });

  final _BarberStatus status;
  final String hours;
  final DateTime? estimatedServiceEndAt;
  final bool estimateIsApproximate;

  bool get isServing => status == _BarberStatus.serving;
}

class _DashboardData {
  const _DashboardData({
    required this.profile,
    required this.barbers,
    required this.services,
    required this.bookings,
    required this.queues,
    required this.barberStatuses,
    required this.barberStatusError,
  });

  final AuthenticatedUser profile;
  final List<Barber> barbers;
  final List<ServiceItem> services;
  final List<Booking> bookings;
  final List<CustomerQueue> queues;
  final List<BarberStatus> barberStatuses;
  final String? barberStatusError;

  _DashboardData withLiveStatus(
    List<Booking> bookingValue,
    List<CustomerQueue> queueValue,
    List<BarberStatus> barberStatusValue,
    String? barberStatusErrorValue,
  ) => _DashboardData(
    profile: profile,
    barbers: barbers,
    services: services,
    bookings: bookingValue,
    queues: queueValue,
    barberStatuses: barberStatusValue,
    barberStatusError: barberStatusErrorValue,
  );
}

class _BarberStatusLoadResult {
  const _BarberStatusLoadResult({this.statuses = const [], this.error});

  final List<BarberStatus> statuses;
  final String? error;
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
