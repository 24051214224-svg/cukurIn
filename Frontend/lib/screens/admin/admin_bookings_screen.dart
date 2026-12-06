import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routing/app_route_observer.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../models/barber.dart';
import '../../models/booking.dart';
import '../../models/booking_details.dart';
import '../../models/service_item.dart';
import '../../services/customer_api_client.dart';
import '../../services/customer_api_exception.dart';
import '../../widgets/app_status_badge.dart';

class AdminBookingsScreen extends StatefulWidget {
  const AdminBookingsScreen({
    super.key,
    required this.apiClient,
    this.initialFilter = 'all',
  });

  final CustomerApiClient apiClient;
  final String initialFilter;

  @override
  State<AdminBookingsScreen> createState() => _AdminBookingsScreenState();
}

class _AdminBookingsScreenState extends State<AdminBookingsScreen>
    with WidgetsBindingObserver, RouteAware {
  static const _filters = <String, String>{
    'all': 'Semua',
    'pending': 'Menunggu',
    'confirmed': 'Dikonfirmasi',
    'in_progress': 'Berlangsung',
    'awaiting_payment': 'Menunggu pembayaran',
    'completed': 'Selesai',
    'cancelled': 'Dibatalkan',
    'no_show': 'Tidak hadir',
  };

  List<Booking> _bookings = const [];
  String _filter = 'all';
  bool _isLoading = true;
  bool _isCreatingWalkIn = false;
  String? _error;
  String? _syncError;
  bool _isRouteActive = true;
  bool _isAppResumed = true;
  ModalRoute<dynamic>? _observedRoute;
  Future<void>? _bookingFetch;
  Timer? _bookingRefreshTimer;
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_filters.containsKey(widget.initialFilter)) {
      _filter = widget.initialFilter;
    }
    _loadBookings();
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
    _refreshAfterReactivation();
  }

  @override
  void didPop() {
    _isRouteActive = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    if (_isAppResumed) {
      _refreshAfterReactivation();
    }
  }

  bool get _canPoll => mounted && _isRouteActive && _isAppResumed;

  Future<void> _refreshBookingsInBackground() async {
    if (!_canPoll || _bookingFetch != null) return;
    await _fetchBookings(showLoading: false);
  }

  Future<void> _refreshAfterReactivation() async {
    final activeFetch = _bookingFetch;
    if (activeFetch != null) {
      await activeFetch;
    }
    if (!_canPoll) return;
    await _refreshBookingsInBackground();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appRouteObserver.unsubscribe(this);
    _bookingRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadBookings() => _fetchBookings(showLoading: true);

  Future<void> _reloadBookingsAfterMutation() async {
    final activeFetch = _bookingFetch;
    if (activeFetch != null) {
      await activeFetch;
    }
    if (!mounted) return;
    await _loadBookings();
  }

  Future<void> _fetchBookings({required bool showLoading}) {
    final activeFetch = _bookingFetch;
    if (activeFetch != null) return activeFetch;

    late final Future<void> request;
    request = _performBookingFetch(showLoading: showLoading).whenComplete(() {
      if (identical(_bookingFetch, request)) {
        _bookingFetch = null;
      }
    });
    _bookingFetch = request;
    return request;
  }

  Future<void> _performBookingFetch({required bool showLoading}) async {
    setState(() {
      _isLoading = showLoading;
      _error = null;
      _syncError = null;
    });
    try {
      final bookings = await widget.apiClient.getBookings();
      if (!mounted) return;
      setState(() {
        _bookings = bookings;
        _isLoading = false;
      });
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (showLoading) {
          _error = error.message;
        } else {
          _syncError = error.message;
        }
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (showLoading) {
          _error = 'Reservasi belum dapat dimuat. Silakan coba lagi.';
        } else {
          _syncError = 'Reservasi belum dapat disinkronkan.';
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _addWalkIn() async {
    if (_isCreatingWalkIn) return;
    setState(() => _isCreatingWalkIn = true);
    try {
      final services = await widget.apiClient.getServices();
      if (!mounted) return;
      setState(() => _isCreatingWalkIn = false);
      if (services.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum ada layanan aktif untuk dipilih.'),
          ),
        );
        return;
      }

      final form = await showDialog<_WalkInFormResult>(
        context: context,
        builder: (_) =>
            _WalkInFormDialog(apiClient: widget.apiClient, services: services),
      );
      if (!mounted || form == null) return;

      final approved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Konfirmasi antrean walk-in'),
          content: Text(
            'Tambahkan ${form.customerName} untuk ${form.service.name} '
            '(${form.service.durationMinutes} menit, ${_formatCurrency(form.service.price)}) '
            'dengan ${form.barberId == null ? 'barber otomatis' : form.barberName}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Kembali'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tambah antrean'),
            ),
          ],
        ),
      );
      if (approved != true || !mounted) return;

      setState(() => _isCreatingWalkIn = true);
      final result = await widget.apiClient.createWalkInQueue(
        customerName: form.customerName,
        phoneNumber: form.phoneNumber,
        serviceId: form.service.id,
        barberId: form.barberId,
      );
      if (!mounted) return;
      final etaMessage = result.estimatedStartAt == null
          ? 'Estimasi tunggu belum dapat dipastikan karena layanan sedang berlangsung.'
          : 'Perkiraan mulai ${_formatDate(result.estimatedStartAt!)} '
                '${_formatTime(result.estimatedStartAt!)}; waktu dapat berubah.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Antrean walk-in #${result.queueNumber} dibuat untuk '
            '${result.customerName} (${result.barberName}). $etaMessage',
          ),
          duration: const Duration(seconds: 6),
        ),
      );
      await _reloadBookingsAfterMutation();
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Antrean walk-in gagal dibuat.')),
      );
    } finally {
      if (mounted) setState(() => _isCreatingWalkIn = false);
    }
  }

  Future<void> _changeStatus(Booking booking, String status) async {
    final (title, action, confirmLabel, successMessage) = switch (status) {
      'confirmed' => (
        'Konfirmasi reservasi?',
        'mengonfirmasi',
        'Konfirmasi',
        'Reservasi berhasil dikonfirmasi.',
      ),
      'in_progress' => (
        'Mulai layanan?',
        'memulai layanan',
        'Mulai layanan',
        'Barber mulai melayani pelanggan.',
      ),
      'completed' => (
        'Selesaikan layanan?',
        'menyelesaikan layanan',
        'Selesaikan',
        'Layanan selesai dan menunggu pembayaran tunai.',
      ),
      _ => (
        'Batalkan reservasi?',
        'membatalkan',
        'Batalkan',
        'Reservasi berhasil dibatalkan.',
      ),
    };
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(
          'Apakah Anda yakin ingin $action reservasi ${booking.bookingCode}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (approved != true) return;

    setState(() => _busyIds.add(booking.id));
    try {
      await widget.apiClient.updateBookingStatus(booking.id, status);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(successMessage)));
      await _reloadBookingsAfterMutation();
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Status reservasi gagal diperbarui.')),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(booking.id));
    }
  }

  Future<void> _checkIn(Booking booking) async {
    await _runBookingAction(
      booking,
      'Check-in pelanggan berhasil dicatat.',
      () => widget.apiClient.checkInBookingManually(booking.id),
    );
  }

  Future<void> _confirmCashPayment(Booking booking) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi pembayaran tunai?'),
        content: Text(
          'Pastikan pembayaran ${_formatCurrency(booking.totalPrice)} '
          'untuk ${booking.bookingCode} sudah diterima.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pembayaran diterima'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    await _runBookingAction(
      booking,
      'Pembayaran tunai dikonfirmasi; reservasi selesai.',
      () => widget.apiClient.confirmCashPayment(booking.id),
    );
  }

  Future<void> _runBookingAction(
    Booking booking,
    String successMessage,
    Future<void> Function() action,
  ) async {
    setState(() => _busyIds.add(booking.id));
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(successMessage)));
      await _reloadBookingsAfterMutation();
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perubahan reservasi gagal disimpan.')),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(booking.id));
    }
  }

  Future<void> _showDetails(Booking booking) async {
    try {
      final details = await widget.apiClient.getBookingDetails(booking.id);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => _BookingDetailsSheet(details: details),
      );
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Detail reservasi gagal dimuat.')),
      );
    }
  }

  List<Booking> get _visibleBookings {
    final items = _filter == 'all'
        ? _bookings
        : _bookings.where((booking) => booking.status == _filter).toList();
    return [...items]..sort((a, b) => b.startAt.compareTo(a.startAt));
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleBookings;
    return Scaffold(
      backgroundColor: AppColors.coolGrey,
      appBar: AppBar(
        title: const Text('Reservasi & Antrean'),
        backgroundColor: AppColors.pureWhite,
        foregroundColor: AppColors.midnightNavy,
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadBookings,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isCreatingWalkIn ? null : _addWalkIn,
                icon: _isCreatingWalkIn
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Tambah Antrean Walk-in'),
              ),
            ),
          ),
          _BookingStatusSummary(
            bookings: _isLoading || _error != null ? null : _bookings,
          ),
          if (_syncError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _syncError!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.error),
                ),
              ),
            ),
          SizedBox(
            height: 58,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              scrollDirection: Axis.horizontal,
              children: _filters.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.value),
                    selected: _filter == entry.key,
                    onSelected: (_) => setState(() => _filter = entry.key),
                    selectedColor: AppColors.softBlueGrey,
                    labelStyle: TextStyle(
                      color: _filter == entry.key
                          ? AppColors.midnightNavy
                          : AppColors.royalNavy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? _MessageState(message: _error!, onRetry: _loadBookings)
                : visible.isEmpty
                ? const _MessageState(
                    message: 'Belum ada reservasi pada kategori ini.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadBookings,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          TweenAnimationBuilder<double>(
                            key: ValueKey(visible[index].id),
                            tween: Tween(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, child) => Opacity(
                              opacity: value,
                              child: Transform.translate(
                                offset: Offset(0, 8 * (1 - value)),
                                child: child,
                              ),
                            ),
                            child: _BookingCard(
                              booking: visible[index],
                              busy: _busyIds.contains(visible[index].id),
                              onDetails: () => _showDetails(visible[index]),
                              onConfirm: visible[index].status == 'pending'
                                  ? () => _changeStatus(
                                      visible[index],
                                      'confirmed',
                                    )
                                  : null,
                              onCancel:
                                  const [
                                    'pending',
                                    'confirmed',
                                  ].contains(visible[index].status)
                                  ? () => _changeStatus(
                                      visible[index],
                                      'cancelled',
                                    )
                                  : null,
                              onCheckIn:
                                  visible[index].status == 'confirmed' &&
                                      visible[index].checkedInAt == null
                                  ? () => _checkIn(visible[index])
                                  : null,
                              onStartService:
                                  visible[index].status == 'confirmed' &&
                                      visible[index].checkedInAt != null
                                  ? () => _changeStatus(
                                      visible[index],
                                      'in_progress',
                                    )
                                  : null,
                              onCompleteService:
                                  visible[index].status == 'in_progress'
                                  ? () => _changeStatus(
                                      visible[index],
                                      'completed',
                                    )
                                  : null,
                              onConfirmCashPayment:
                                  visible[index].status == 'awaiting_payment'
                                  ? () => _confirmCashPayment(visible[index])
                                  : null,
                            ),
                          ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _BookingStatusSummary extends StatelessWidget {
  const _BookingStatusSummary({required this.bookings});

  final List<Booking>? bookings;

  static const _statuses = <(String, String, IconData)>[
    ('pending', 'Menunggu konfirmasi', Icons.mark_email_unread_outlined),
    ('confirmed', 'Terkonfirmasi', Icons.event_available_outlined),
    ('in_progress', 'Sedang dilayani', Icons.content_cut_rounded),
    ('awaiting_payment', 'Menunggu pembayaran', Icons.payments_outlined),
    ('completed', 'Selesai', Icons.task_alt_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan status',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppColors.deepNavy,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.space8),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 900) {
                return Row(
                  children: List.generate(_statuses.length, (index) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: index == _statuses.length - 1
                              ? 0
                              : AppSpacing.space8,
                        ),
                        child: _summaryCard(context, index),
                      ),
                    );
                  }),
                );
              }
              return SizedBox(
                height: 68,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _statuses.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.space8),
                  itemBuilder: (context, index) =>
                      SizedBox(width: 164, child: _summaryCard(context, index)),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(BuildContext context, int index) {
    final (status, label, icon) = _statuses[index];
    final currentBookings = bookings;
    final count = currentBookings == null
        ? '—'
        : '${currentBookings.where((booking) => booking.status == status).length}';
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.space12,
        vertical: AppSpacing.space8,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.oceanBlue),
          const SizedBox(width: AppSpacing.space8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                Text(
                  count,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.deepNavy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.busy,
    required this.onDetails,
    this.onConfirm,
    this.onCancel,
    this.onCheckIn,
    this.onStartService,
    this.onCompleteService,
    this.onConfirmCashPayment,
  });

  final Booking booking;
  final bool busy;
  final VoidCallback onDetails;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final VoidCallback? onCheckIn;
  final VoidCallback? onStartService;
  final VoidCallback? onCompleteService;
  final VoidCallback? onConfirmCashPayment;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.pureWhite,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    booking.bookingCode,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.midnightNavy,
                    ),
                  ),
                ),
                _StatusPill(status: booking.status),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppStatusBadge(
                  label: booking.source == 'walk_in' ? 'Walk-in' : 'Online',
                  tone: booking.source == 'walk_in'
                      ? AppStatusTone.success
                      : AppStatusTone.information,
                ),
                if (booking.queueNumber != null)
                  AppStatusBadge(
                    label: 'Antrean #${booking.queueNumber}',
                    tone: AppStatusTone.information,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              booking.customerName ?? 'Pelanggan',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.deepNavy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _BookingMeta(
                  icon: Icons.content_cut_outlined,
                  label: 'Barber: ${booking.barberName}',
                ),
                _BookingMeta(
                  icon: Icons.design_services_outlined,
                  label: '${booking.itemCount} layanan',
                ),
                _BookingMeta(
                  icon: Icons.payments_outlined,
                  label: _formatCurrency(booking.totalPrice),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _BookingMeta(
              icon: Icons.schedule_rounded,
              label: booking.source == 'walk_in'
                  ? booking.estimatedStartAt == null
                        ? 'Estimasi mulai belum dapat dipastikan'
                        : 'Estimasi ${_formatDate(booking.estimatedStartAt!)} '
                              '${_formatTime(booking.estimatedStartAt!)}'
                  : '${_formatDate(booking.startAt)} • ${_formatTime(booking.startAt)}',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onDetails,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Detail'),
                ),
                if (onConfirm != null)
                  FilledButton.icon(
                    onPressed: busy ? null : onConfirm,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Konfirmasi'),
                  ),
                if (onCancel != null)
                  TextButton.icon(
                    onPressed: busy ? null : onCancel,
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Batalkan'),
                  ),
                if (onCheckIn != null)
                  OutlinedButton.icon(
                    onPressed: busy ? null : onCheckIn,
                    icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                    label: const Text('Check-in manual'),
                  ),
                if (onStartService != null)
                  FilledButton.icon(
                    onPressed: busy ? null : onStartService,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Mulai layanan'),
                  ),
                if (onCompleteService != null)
                  FilledButton.icon(
                    onPressed: busy ? null : onCompleteService,
                    icon: const Icon(Icons.done_all_rounded, size: 18),
                    label: const Text('Selesaikan layanan'),
                  ),
                if (onConfirmCashPayment != null)
                  FilledButton.icon(
                    onPressed: busy ? null : onConfirmCashPayment,
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: const Text('Konfirmasi tunai'),
                  ),
                if (busy)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingMeta extends StatelessWidget {
  const _BookingMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.oceanBlue),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'pending' => 'Menunggu',
      'confirmed' => 'Dikonfirmasi',
      'in_progress' => 'Berlangsung',
      'awaiting_payment' => 'Menunggu pembayaran',
      'completed' => 'Selesai',
      'cancelled' => 'Dibatalkan',
      'no_show' => 'Tidak hadir',
      _ => status,
    };
    return AppStatusBadge.forStatus(status: status, label: label);
  }
}

class _BookingDetailsSheet extends StatelessWidget {
  const _BookingDetailsSheet({required this.details});
  final BookingDetails details;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Detail ${details.bookingCode}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.midnightNavy,
                ),
              ),
              const SizedBox(height: 16),
              _DetailLine(label: 'Pelanggan', value: details.customerName),
              _DetailLine(
                label: 'Sumber',
                value: details.source == 'walk_in' ? 'Walk-in' : 'Online',
              ),
              _DetailLine(label: 'Barber', value: details.barberName),
              _DetailLine(
                label: 'Jadwal',
                value:
                    '${_formatDate(details.startAt)} • ${_formatTime(details.startAt)}–${_formatTime(details.endAt)}',
              ),
              _DetailLine(label: 'Status', value: _statusLabel(details.status)),
              _DetailLine(
                label: 'Catatan',
                value: details.notes?.isNotEmpty == true ? details.notes! : '-',
              ),
              const Divider(height: 28),
              const Text(
                'Layanan',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.midnightNavy,
                ),
              ),
              const SizedBox(height: 8),
              for (final item in details.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${item.serviceName} × ${item.quantity}'),
                      ),
                      Text(_formatCurrency(item.subtotal)),
                    ],
                  ),
                ),
              const Divider(height: 28),
              _DetailLine(
                label: 'Diskon',
                value: _formatCurrency(details.discountAmount),
              ),
              _DetailLine(
                label: 'Total',
                value: _formatCurrency(details.totalPrice),
                strong: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.label,
    required this.value,
    this.strong = false,
  });
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 105,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.royalNavy),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: AppColors.midnightNavy,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.event_busy_outlined,
            size: 42,
            color: AppColors.oceanBlue,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ],
      ),
    ),
  );
}

class _WalkInFormResult {
  const _WalkInFormResult({
    required this.customerName,
    required this.phoneNumber,
    required this.service,
    required this.barberId,
    required this.barberName,
  });

  final String customerName;
  final String? phoneNumber;
  final ServiceItem service;
  final String? barberId;
  final String barberName;
}

class _WalkInFormDialog extends StatefulWidget {
  const _WalkInFormDialog({required this.apiClient, required this.services});

  final CustomerApiClient apiClient;
  final List<ServiceItem> services;

  @override
  State<_WalkInFormDialog> createState() => _WalkInFormDialogState();
}

class _WalkInFormDialogState extends State<_WalkInFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _serviceId;
  String? _barberId;
  List<Barber> _barbers = const [];
  bool _isAutomatic = true;
  bool _isLoadingBarbers = false;
  String? _barberError;

  ServiceItem? get _selectedService {
    for (final service in widget.services) {
      if (service.id == _serviceId) return service;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _serviceId = widget.services.first.id;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadBarbers(String serviceId) async {
    setState(() {
      _isLoadingBarbers = true;
      _barberError = null;
      _barberId = null;
    });
    try {
      final barbers = await widget.apiClient.getAvailableBarbers(
        date: DateTime.now(),
        serviceIds: [serviceId],
      );
      if (!mounted) return;
      setState(() {
        _barbers = barbers;
        _isLoadingBarbers = false;
        if (barbers.isEmpty) {
          _barberError = 'Belum ada barber aktif yang dapat menerima layanan ini hari ini.';
        }
      });
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _barbers = const [];
        _barberError = error.message;
        _isLoadingBarbers = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _barbers = const [];
        _barberError = 'Daftar barber tidak dapat dimuat.';
        _isLoadingBarbers = false;
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate() ||
        _selectedService == null ||
        (!_isAutomatic && (_barberId == null || _isLoadingBarbers))) {
      return;
    }
    Barber? barber;
    for (final item in _barbers) {
      if (item.id == _barberId) barber = item;
    }
    if (!_isAutomatic && barber == null) return;
    Navigator.pop(
      context,
      _WalkInFormResult(
        customerName: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        service: _selectedService!,
        barberId: _isAutomatic ? null : _barberId,
        barberName: _isAutomatic ? 'barber otomatis' : barber!.fullName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Antrean Walk-in'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Nama pelanggan',
                    hintText: 'Masukkan nama pelanggan',
                  ),
                  validator: (value) => value?.trim().isNotEmpty == true
                      ? null
                      : 'Nama pelanggan wajib diisi.',
                ),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 20,
                  decoration: const InputDecoration(
                    labelText: 'Nomor telepon (opsional)',
                  ),
                  validator: (value) {
                    final phone = value?.trim() ?? '';
                    if (phone.isNotEmpty &&
                        !RegExp(r'^[+0-9()\-\s]{1,20}$').hasMatch(phone)) {
                      return 'Format nomor telepon tidak valid.';
                    }
                    return null;
                  },
                ),
                DropdownButtonFormField<String>(
                  initialValue: _serviceId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Layanan'),
                  items: widget.services
                      .map(
                        (service) => DropdownMenuItem(
                          value: service.id,
                          child: Text(
                            service.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _serviceId = value;
                      _barberId = null;
                      _barbers = const [];
                      _barberError = null;
                    });
                    if (!_isAutomatic) _loadBarbers(value);
                  },
                  validator: (value) => value == null ? 'Pilih layanan.' : null,
                ),
                if (_selectedService case final service?)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${_formatCurrency(service.price)} • '
                        '${service.durationMinutes} menit',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.auto_awesome_outlined),
                      label: Text('Otomatis'),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.person_search_outlined),
                      label: Text('Manual'),
                    ),
                  ],
                  selected: {_isAutomatic},
                  onSelectionChanged: (selection) {
                    final automatic = selection.first;
                    setState(() {
                      _isAutomatic = automatic;
                      _barberId = null;
                    });
                    final serviceId = _serviceId;
                    if (!automatic && serviceId != null) {
                      _loadBarbers(serviceId);
                    }
                  },
                ),
                if (!_isAutomatic) ...[
                  if (_isLoadingBarbers)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    )
                  else if (_barbers.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: _barberId,
                      decoration: const InputDecoration(labelText: 'Barber'),
                      items: _barbers
                          .map(
                            (barber) => DropdownMenuItem(
                              value: barber.id,
                              child: Text(barber.fullName),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setState(() => _barberId = value),
                      validator: (value) =>
                          value == null ? 'Pilih barber.' : null,
                    ),
                  if (_barberError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _barberError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isLoadingBarbers ? null : _submit,
          child: const Text('Lanjut konfirmasi'),
        ),
      ],
    );
  }
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String _formatTime(DateTime value) {
  final local = value.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _formatCurrency(double value) =>
    'Rp ${value.toStringAsFixed(0).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.')}';
String _statusLabel(String status) => switch (status) {
  'pending' => 'Menunggu',
  'confirmed' => 'Dikonfirmasi',
  'in_progress' => 'Berlangsung',
  'completed' => 'Selesai',
  'cancelled' => 'Dibatalkan',
  'no_show' => 'Tidak hadir',
  _ => status,
};
