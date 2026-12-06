import 'package:flutter/material.dart';

import '../../core/business_time.dart';
import '../../core/constants/app_colors.dart';
import '../../core/formatters/customer_formatters.dart';
import '../../models/barber.dart';
import '../../models/barber_schedule.dart';
import '../../models/booking_details.dart';
import '../../models/booking_request.dart';
import '../../models/service_item.dart';
import '../../core/routing/app_routes.dart';
import '../../services/auth_exception.dart';
import '../../services/auth_service.dart';
import '../../services/customer_api_client.dart';
import '../../services/customer_api_exception.dart';
import '../../widgets/app_button.dart';

class BookingFlowScreen extends StatefulWidget {
  const BookingFlowScreen({
    super.key,
    required this.authService,
    required this.customerApiClient,
    this.initialBarberId,
  });

  final AuthService authService;
  final CustomerApiClient customerApiClient;
  final String? initialBarberId;

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  static const _weekdayNames = [
    'Minggu',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

  late Future<List<ServiceItem>> _servicesFuture;
  Future<List<Barber>>? _barbersFuture;
  Future<BarberWeeklySchedule>? _scheduleFuture;
  final Map<String, ServiceItem> _selectedServices = {};
  Barber? _selectedBarber;
  String? _preferredBarberId;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  BookingDetails? _createdBooking;
  CreateBookingRequest? _pendingRequest;
  String? _dateTimeError;
  String? _barberAvailabilityMessage;
  String? _serviceSelectionNotice;
  String? _submissionError;
  bool _isSubmitting = false;
  bool _isCheckingBarberAvailability = false;
  bool _dateAvailabilityVerified = false;
  bool _isBarberPinned = false;
  bool _isChangingBarber = false;
  bool _submissionMayHaveSucceeded = false;
  bool _needsReconciliation = false;
  bool _redirectScheduled = false;
  int _dateAvailabilityRequestId = 0;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _preferredBarberId = widget.initialBarberId;
    _isBarberPinned = widget.initialBarberId != null;
    _servicesFuture = _loadServicesForSelectedBarber();
  }

  Future<List<ServiceItem>> _loadServicesForSelectedBarber() {
    final barberId = _isBarberPinned ? _preferredBarberId : null;
    return barberId == null
        ? widget.customerApiClient.getServices()
        : widget.customerApiClient.getBookableServicesForBarber(barberId);
  }

  int get _estimatedDurationMinutes => _selectedServices.values.fold(
    0,
    (total, service) => total + service.durationMinutes,
  );

  double get _estimatedTotal => _selectedServices.values.fold(
    0,
    (total, service) => total + service.price,
  );

  void _toggleService(ServiceItem service) {
    _dateAvailabilityRequestId++;
    setState(() {
      _preferredBarberId = _selectedBarber?.id ?? _preferredBarberId;
      if (_selectedServices.containsKey(service.id)) {
        _selectedServices.remove(service.id);
      } else {
        _selectedServices[service.id] = service;
      }
      _barbersFuture = null;
      _selectedBarber = null;
      _scheduleFuture = null;
      _selectedTime = null;
      _isCheckingBarberAvailability = false;
      _dateAvailabilityVerified = false;
      _dateTimeError = null;
      _barberAvailabilityMessage = null;
      _serviceSelectionNotice = null;
    });
  }

  void _continueToBarbers() {
    if (_selectedServices.isEmpty) {
      return;
    }
    setState(() {
      _step = 1;
    });
    _reloadBarbersForSelectedDate();
  }

  Future<void> _reloadBarbersForSelectedDate() async {
    final date = _selectedDate;
    final selectedBarberId = _selectedBarber?.id ?? _preferredBarberId;
    final requestId = ++_dateAvailabilityRequestId;
    final future = widget.customerApiClient.getAvailableBarbers(
      date: date,
      serviceIds: _selectedServices.keys.toList(growable: false),
    );
    setState(() {
      _barbersFuture = future;
      _barberAvailabilityMessage = null;
      _isCheckingBarberAvailability = date != null;
      _dateAvailabilityVerified = false;
    });

    try {
      final availableBarbers = await future;
      if (!mounted || requestId != _dateAvailabilityRequestId) return;
      setState(() {
        _isCheckingBarberAvailability = false;
        _dateAvailabilityVerified = date != null;
        if (selectedBarberId != null) {
          Barber? matchingBarber;
          for (final barber in availableBarbers) {
            if (barber.id == selectedBarberId) {
              matchingBarber = barber;
              break;
            }
          }

          if (matchingBarber == null) {
            _selectedBarber = null;
            _scheduleFuture = null;
            _selectedTime = null;
            _barberAvailabilityMessage = _isBarberPinned
                ? 'Barber pilihan tidak dapat mengerjakan semua layanan atau tidak tersedia pada tanggal ini. Pilih Ganti Barber hanya jika ingin mengubah pilihan.'
                : 'Barber tidak tersedia pada tanggal tersebut. Silakan pilih barber lain.';
          } else if (_selectedBarber?.id != matchingBarber.id) {
            _selectedBarber = matchingBarber;
            _scheduleFuture = widget.customerApiClient.getBarberSchedules(
              matchingBarber.id,
            );
            _selectedTime = null;
          }
        }
      });
    } catch (error) {
      if (!mounted || requestId != _dateAvailabilityRequestId) return;
      setState(() {
        _isCheckingBarberAvailability = false;
        _dateAvailabilityVerified = false;
        _barberAvailabilityMessage =
            'Ketersediaan barber tidak dapat diperiksa. ${_errorMessage(error)}';
      });
    }
  }

  void _continueToDateTime() {
    if (_selectedBarber == null) {
      return;
    }
    setState(() {
      _step = 2;
    });
  }

  void _continueToSummary() {
    final date = _selectedDate;
    final time = _selectedTime;
    if (date == null ||
        time == null ||
        !_dateAvailabilityVerified ||
        _isCheckingBarberAvailability) {
      return;
    }
    setState(() {
      _step = 3;
      _submissionError = null;
    });
  }

  void _selectBarber(Barber barber) {
    final isExplicitPinnedChange = _isBarberPinned && _isChangingBarber;
    if (_selectedBarber?.id == barber.id) {
      if (isExplicitPinnedChange) {
        setState(() => _isChangingBarber = false);
      }
      return;
    }
    _dateAvailabilityRequestId++;
    if (isExplicitPinnedChange) {
      setState(() {
        _selectedBarber = barber;
        _preferredBarberId = barber.id;
        _isChangingBarber = false;
        _selectedServices.clear();
        _servicesFuture = _loadServicesForSelectedBarber();
        _barbersFuture = null;
        _scheduleFuture = null;
        _selectedDate = null;
        _selectedTime = null;
        _isCheckingBarberAvailability = false;
        _dateAvailabilityVerified = false;
        _dateTimeError = null;
        _barberAvailabilityMessage = null;
        _serviceSelectionNotice =
            'Barber diubah. Pilih layanan yang didukung barber ini.';
        _step = 0;
      });
      return;
    }

    setState(() {
      _selectedBarber = barber;
      _preferredBarberId = barber.id;
      _scheduleFuture = widget.customerApiClient.getBarberSchedules(barber.id);
      _selectedTime = null;
      _isCheckingBarberAvailability = false;
      _dateAvailabilityVerified = _selectedDate != null;
      _dateTimeError = null;
      _barberAvailabilityMessage = null;
    });
  }

  void _startBarberChange() {
    if (!_isBarberPinned) return;
    final shouldLoadBarbers = _step == 0 || _barbersFuture == null;
    setState(() {
      _isChangingBarber = true;
      if (_step == 0) {
        _step = 1;
      }
    });
    if (shouldLoadBarbers) {
      _reloadBarbersForSelectedDate();
    }
  }

  void _cancelBarberChange() {
    setState(() => _isChangingBarber = false);
  }

  void _goBack() {
    if (_isSubmitting || _submissionMayHaveSucceeded || _needsReconciliation) {
      return;
    }
    if (_step > 0) {
      final previousStep = _step;
      setState(() {
        _step--;
        if (previousStep == 1 && _isChangingBarber) {
          _isChangingBarber = false;
        }
      });
      if (previousStep == 2) {
        _reloadBarbersForSelectedDate();
      }
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _step == 0 || _step == 4,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) {
          _goBack();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.coolGrey,
        appBar: AppBar(
          backgroundColor: AppColors.pureWhite,
          leading: IconButton(
            tooltip: _step == 0
                ? 'Kembali'
                : _step == 4
                ? 'Tutup'
                : 'Kembali',
            onPressed: _step == 4 ? _leaveFlow : _goBack,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(_pageTitle),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final availableHeight = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : MediaQuery.sizeOf(context).height;
            return Center(
              child: SizedBox(
                width: availableWidth > 820 ? 820 : availableWidth,
                height: availableHeight,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: _step == 4
                          ? const SizedBox.shrink()
                          : _buildStepIndicator(),
                    ),
                    Expanded(
                      child: switch (_step) {
                        0 => _buildServicesStep(),
                        1 => _buildBarbersStep(),
                        2 => _buildDateTimeStep(),
                        3 => _buildSummaryStep(),
                        _ => _buildSuccessStep(),
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        bottomNavigationBar: _buildFooter(),
      ),
    );
  }

  String get _pageTitle => switch (_step) {
    0 => 'Pilih layanan',
    1 =>
      _isBarberPinned
          ? (_isChangingBarber ? 'Ganti barber' : 'Barber pilihan')
          : 'Pilih barber',
    2 => 'Tanggal & jam',
    3 => 'Ringkasan pesanan',
    _ => 'Reservasi dibuat',
  };

  Widget _buildStepIndicator() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'LANGKAH ${_step + 1} DARI 4',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.oceanBlue,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (_step + 1) / 4,
            minHeight: 5,
            backgroundColor: AppColors.softBlueGrey,
            color: AppColors.midnightNavy,
          ),
        ),
      ],
    );
  }

  Widget _buildServicesStep() {
    return FutureBuilder<List<ServiceItem>>(
      future: _servicesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _stateMessage(
            icon: Icons.content_cut_rounded,
            title: 'Memuat layanan',
            message: 'Mengambil layanan terbaru dari CukurIn.',
            isLoading: true,
          );
        }
        if (snapshot.hasError) {
          return _stateMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Layanan belum dapat dimuat',
            message: _errorMessage(snapshot.error),
            actionLabel: 'Coba lagi',
            onAction: () {
              setState(() {
                _servicesFuture = _loadServicesForSelectedBarber();
              });
            },
          );
        }

        final services = snapshot.data ?? const <ServiceItem>[];
        if (services.isEmpty) {
          return _stateMessage(
            icon: Icons.content_cut_rounded,
            title: _isBarberPinned
                ? 'Barber belum memiliki layanan aktif'
                : 'Belum ada layanan',
            message: _isBarberPinned
                ? 'Tidak ada layanan aktif yang dapat dikerjakan barber pilihan. Pilih Ganti Barber jika ingin menggunakan barber lain.'
                : 'Layanan yang tersedia akan tampil di sini.',
            actionLabel: _isBarberPinned ? 'Ganti Barber' : null,
            onAction: _isBarberPinned ? _startBarberChange : null,
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          children: [
            Text(
              _isBarberPinned
                  ? 'Pilih layanan untuk barber pilihan'
                  : 'Pilih satu atau beberapa layanan',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.midnightNavy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              _isBarberPinned
                  ? 'Hanya layanan aktif yang dapat dikerjakan barber pilihan yang ditampilkan.'
                  : 'Harga dan durasi akhir akan dihitung kembali oleh server.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.royalNavy),
            ),
            if (_serviceSelectionNotice != null) ...[
              const SizedBox(height: 8),
              _inlineError(_serviceSelectionNotice!),
            ],
            const SizedBox(height: 14),
            ...services.map(_buildServiceOption),
          ],
        );
      },
    );
  }

  Widget _buildServiceOption(ServiceItem service) {
    final selected = _selectedServices.containsKey(service.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? AppColors.softBlueGrey : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.oceanBlue : AppColors.softBlueGrey,
          ),
        ),
        child: InkWell(
          key: ValueKey('service-${service.id}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => _toggleService(service),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Checkbox(
                  value: selected,
                  activeColor: AppColors.midnightNavy,
                  onChanged: (_) => _toggleService(service),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service.name,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.midnightNavy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (service.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 3),
                        Text(
                          service.description!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.royalNavy),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        '${service.durationMinutes} menit',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: AppColors.royalNavy),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatCustomerCurrency(service.price),
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.midnightNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBarbersStep() {
    final future = _barbersFuture;
    if (future == null) {
      return _stateMessage(
        icon: Icons.person_search_outlined,
        title: 'Pilih layanan terlebih dahulu',
        message: 'Pilihan layanan diperlukan sebelum memilih barber.',
      );
    }

    return FutureBuilder<List<Barber>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _stateMessage(
            icon: Icons.person_search_outlined,
            title: 'Memuat barber',
            message: 'Mengambil barber yang tersedia.',
            isLoading: true,
          );
        }
        if (snapshot.hasError) {
          return _stateMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Barber belum dapat dimuat',
            message: _errorMessage(snapshot.error),
            actionLabel: 'Coba lagi',
            onAction: _reloadBarbersForSelectedDate,
          );
        }

        final barbers = snapshot.data ?? const <Barber>[];
        if (_isBarberPinned && !_isChangingBarber) {
          return _buildPinnedBarberStep();
        }
        if (barbers.isEmpty) {
          if (_isBarberPinned && _isChangingBarber) {
            return _stateMessage(
              icon: Icons.person_search_outlined,
              title: 'Tidak ada barber pengganti yang cocok',
              message: 'Barber lain tidak dapat mengerjakan layanan yang dipilih. Pilihan barber tetap tidak berubah.',
              actionLabel: 'Batal ganti barber',
              onAction: _cancelBarberChange,
            );
          }
          return _stateMessage(
            icon: Icons.person_search_outlined,
            title: 'Belum ada barber tersedia',
            message: _selectedDate == null
                ? 'Pilih tanggal untuk mencari barber dengan jadwal kerja yang sesuai.'
                : 'Tidak ada barber tersedia pada ${_formatDate(_selectedDate!)}. Coba tanggal lain.',
            actionLabel: _selectedDate == null
                ? 'Pilih tanggal'
                : 'Ubah tanggal',
            onAction: _chooseDate,
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          children: [
            Text(
              _isBarberPinned ? 'Pilih barber pengganti' : 'Pilih barber',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.midnightNavy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              _isBarberPinned
                  ? 'Daftar hanya memuat barber yang dapat mengerjakan layanan dipilih.'
                  : '${_selectedServices.length} layanan dipilih',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.royalNavy),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isCheckingBarberAvailability ? null : _chooseDate,
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: Text(
                _selectedDate == null
                    ? 'Pilih tanggal ketersediaan'
                    : 'Tanggal: ${_formatDate(_selectedDate!)} · Ubah',
              ),
            ),
            if (_selectedDate != null) ...[
              const SizedBox(height: 4),
              Text(
                'Ketersediaan untuk ${_formatDate(_selectedDate!)}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.royalNavy),
              ),
            ],
            if (_barberAvailabilityMessage != null) ...[
              const SizedBox(height: 10),
              _inlineError(_barberAvailabilityMessage!),
            ],
            if (_isBarberPinned && _isChangingBarber) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: _cancelBarberChange,
                child: const Text('Batal ganti barber'),
              ),
            ],
            const SizedBox(height: 14),
            ...barbers.map(_buildBarberOption),
            if (_selectedBarber case final barber?) ...[
              const SizedBox(height: 8),
              _buildWeeklySchedule(barber),
            ],
          ],
        );
      },
    );
  }

  Widget _buildPinnedBarberStep() {
    final barber = _selectedBarber;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Text(
          'Reservasi tetap menggunakan barber yang dipilih dari dashboard.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.royalNavy),
        ),
        const SizedBox(height: 12),
        if (barber == null)
          _inlineError(
            _barberAvailabilityMessage ?? 'Barber pilihan belum dapat dipastikan untuk layanan ini. Pilihan tidak diubah otomatis.',
          )
        else ...[
          _buildBarberOption(barber),
          _buildWeeklySchedule(barber),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _startBarberChange,
          icon: const Icon(Icons.swap_horiz_rounded),
          label: const Text('Ganti Barber'),
        ),
      ],
    );
  }

  Widget _buildDateTimeStep() {
    final barber = _selectedBarber;
    final future = _scheduleFuture;
    if (barber == null || future == null) {
      return _stateMessage(
        icon: Icons.schedule_outlined,
        title: 'Pilih barber terlebih dahulu',
        message: 'Kembali ke langkah barber untuk melanjutkan.',
      );
    }

    return FutureBuilder<BarberWeeklySchedule>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _stateMessage(
            icon: Icons.schedule_outlined,
            title: 'Memuat jadwal kerja',
            message: 'Mengambil jadwal mingguan barber.',
            isLoading: true,
          );
        }
        if (snapshot.hasError) {
          return _stateMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Jadwal belum dapat dimuat',
            message: _errorMessage(snapshot.error),
            actionLabel: 'Coba lagi',
            onAction: () {
              setState(() {
                _scheduleFuture = widget.customerApiClient.getBarberSchedules(
                  barber.id,
                );
              });
            },
          );
        }

        final schedule = snapshot.data!;
        if (!schedule.barberIsAvailable) {
          return _stateMessage(
            icon: Icons.event_busy_outlined,
            title: 'Barber tidak tersedia',
            message: 'Pilih barber lain untuk melanjutkan reservasi.',
          );
        }
        return _buildDateTimeContent(schedule);
      },
    );
  }

  Widget _buildDateTimeContent(BarberWeeklySchedule weeklySchedule) {
    final date = _selectedDate;
    final daySchedules = date == null
        ? const <BarberSchedule>[]
        : _schedulesForDate(weeklySchedule, date);
    final hasPossibleTime =
        date != null &&
        _dateAvailabilityVerified &&
        !_isCheckingBarberAvailability &&
        _hasPossibleStartTime(date, daySchedules);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Text(
          'Pilih tanggal dan jam mulai',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppColors.midnightNavy,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Jam kerja ditampilkan dari jadwal barber. Ketersediaan slot '
          'dikonfirmasi server saat booking dikirim.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.royalNavy),
        ),
        const SizedBox(height: 14),
        _schedulePanel(
          child: Row(
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                color: AppColors.oceanBlue,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  date == null ? 'Tanggal belum dipilih' : _formatDate(date),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.midnightNavy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton(
                key: const ValueKey('choose-booking-date'),
                onPressed: _chooseDate,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                child: Text(date == null ? 'Pilih tanggal' : 'Ubah'),
              ),
            ],
          ),
        ),
        if (_isCheckingBarberAvailability) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(
            'Memeriksa barber yang tersedia pada tanggal ini.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.royalNavy),
          ),
        ],
        if (date != null) ...[
          const SizedBox(height: 14),
          Text(
            'Jam kerja ${_weekdayNames[date.weekday % 7]}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppColors.midnightNavy,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (daySchedules.isEmpty)
            _schedulePanel(
              child: _scheduleEmptyMessage(
                'Tidak ada jam kerja yang tersedia pada hari ini.',
              ),
            )
          else
            _schedulePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...daySchedules.map(_buildSelectedDaySchedule),
                  const SizedBox(height: 4),
                  Text(
                    'Rentang kerja bukan konfirmasi slot kosong.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.royalNavy),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          if (hasPossibleTime)
            OutlinedButton.icon(
              key: const ValueKey('choose-booking-time'),
              onPressed: () => _chooseStartTime(weeklySchedule, date),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
              icon: const Icon(Icons.access_time_rounded),
              label: Text(
                _selectedTime == null
                    ? 'Pilih jam mulai'
                    : 'Jam mulai ${_formatTime(_selectedTime!)}',
              ),
            )
          else if (daySchedules.isNotEmpty)
            _schedulePanel(
              child: Text(
                'Estimasi durasi $_estimatedDurationMinutes menit tidak muat '
                'dalam jam kerja barber pada tanggal ini.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.royalNavy),
              ),
            ),
          if (_dateTimeError != null) ...[
            const SizedBox(height: 10),
            _inlineError(_dateTimeError!),
          ],
        ],
      ],
    );
  }

  List<BarberSchedule> _schedulesForDate(
    BarberWeeklySchedule weeklySchedule,
    DateTime date,
  ) {
    return weeklySchedule.schedules
        .where(
          (schedule) =>
              schedule.isAvailable &&
              schedule.hasBookableBusinessHours &&
              schedule.dayOfWeek == date.weekday % 7,
        )
        .toList(growable: false);
  }

  Widget _buildSelectedDaySchedule(BarberSchedule schedule) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          const Icon(
            Icons.schedule_rounded,
            size: 18,
            color: AppColors.oceanBlue,
          ),
          const SizedBox(width: 8),
          Text(
            '${_displayMinuteOfDay(schedule.bookableStartMinute)} – '
            '${_displayMinuteOfDay(schedule.bookableEndMinute)}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.midnightNavy,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  bool _hasPossibleStartTime(DateTime date, List<BarberSchedule> schedules) {
    return _availableStartMinutes(date, schedules).isNotEmpty;
  }

  List<int> _availableStartMinutes(
    DateTime date,
    List<BarberSchedule> schedules,
  ) {
    final now = businessNow();
    if (DateUtils.dateOnly(date).isBefore(DateUtils.dateOnly(now))) {
      return const [];
    }
    final isToday = _isSameDate(date, now);
    final earliestStartMinute = isToday
        ? now.hour * 60 + now.minute + 1
        : businessOpeningMinute;
    final options = <int>{};
    for (final schedule in schedules) {
      options.addAll(
        schedule.startMinutesForDuration(
          _estimatedDurationMinutes,
          earliestStartMinute: earliestStartMinute,
        ),
      );
    }
    return options.toList()..sort();
  }

  Future<void> _chooseDate() async {
    final now = businessNow();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDate = _selectedDate;
    final initialDate = selectedDate != null && !selectedDate.isBefore(today)
        ? selectedDate
        : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: DateTime(9999, 12, 31),
      helpText: 'Pilih tanggal reservasi',
    );
    if (!mounted || picked == null) {
      return;
    }
    final date = DateTime(picked.year, picked.month, picked.day);
    final requestId = ++_dateAvailabilityRequestId;
    final barbersFuture = widget.customerApiClient.getAvailableBarbers(
      date: date,
      serviceIds: _selectedServices.keys.toList(growable: false),
    );
    setState(() {
      _selectedDate = date;
      _selectedTime = null;
      _dateTimeError = null;
      _barberAvailabilityMessage = null;
      _barbersFuture = barbersFuture;
      _isCheckingBarberAvailability = true;
      _dateAvailabilityVerified = false;
    });

    try {
      final availableBarbers = await barbersFuture;
      if (!mounted || requestId != _dateAvailabilityRequestId) {
        return;
      }

      setState(() {
        _isCheckingBarberAvailability = false;
        _dateAvailabilityVerified = true;
        final selectedBarber = _selectedBarber;
        if (selectedBarber != null &&
            !availableBarbers.any((barber) => barber.id == selectedBarber.id)) {
          _selectedBarber = null;
          _scheduleFuture = null;
          _step = 1;
          _barberAvailabilityMessage = _isBarberPinned
              ? 'Barber pilihan tidak tersedia pada tanggal ini. Ganti Barber hanya jika ingin memilih barber lain.'
              : 'Barber ini tidak tersedia pada tanggal tersebut. Pilih barber lain.';
        }
      });
    } catch (error) {
      if (!mounted || requestId != _dateAvailabilityRequestId) {
        return;
      }

      setState(() {
        _isCheckingBarberAvailability = false;
        _dateAvailabilityVerified = false;
        _dateTimeError =
            'Ketersediaan barber tidak dapat diperiksa. ${_errorMessage(error)}';
      });
    }
  }

  Future<void> _chooseStartTime(
    BarberWeeklySchedule weeklySchedule,
    DateTime date,
  ) async {
    if (!_dateAvailabilityVerified || _isCheckingBarberAvailability) {
      return;
    }
    final schedules = _schedulesForDate(weeklySchedule, date);
    final options = _availableStartMinutes(date, schedules);
    if (options.isEmpty) {
      return;
    }

    final pickedMinute = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pilih jam mulai'),
        content: SizedBox(
          width: 320,
          height: 360,
          child: ListView.builder(
            key: const ValueKey('booking-time-options'),
            itemCount: options.length,
            itemBuilder: (context, index) {
              final minute = options[index];
              return ListTile(
                key: ValueKey('booking-time-$minute'),
                dense: true,
                title: Text(_displayMinuteOfDay(minute)),
                onTap: () => Navigator.of(context).pop(minute),
              );
            },
          ),
        ),
      ),
    );
    if (!mounted || pickedMinute == null) {
      return;
    }

    setState(() {
      _selectedTime = TimeOfDay(
        hour: pickedMinute ~/ 60,
        minute: pickedMinute % 60,
      );
      _dateTimeError = null;
    });
  }

  bool _isSameDate(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildSummaryStep() {
    final date = _selectedDate;
    final time = _selectedTime;
    final barber = _selectedBarber;
    if (date == null || time == null || barber == null) {
      return _stateMessage(
        icon: Icons.receipt_long_outlined,
        title: 'Ringkasan belum tersedia',
        message: 'Pilih layanan, barber, tanggal, dan jam terlebih dahulu.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Text(
          'Periksa pesanan Anda',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppColors.midnightNavy,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        _schedulePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _summaryHeading('LAYANAN'),
              const SizedBox(height: 8),
              ..._selectedServices.values.map(
                (service) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          service.name,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.midnightNavy),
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
                ),
              ),
              const Divider(height: 20),
              _summaryRow('Barber', barber.fullName),
              _summaryRow('Tanggal', _formatDate(date)),
              _summaryRow('Jam mulai', _formatTime(time)),
              _summaryRow(
                'Estimasi durasi',
                '$_estimatedDurationMinutes menit',
              ),
              const Divider(height: 20),
              _summaryRow(
                'Estimasi total',
                formatCustomerCurrency(_estimatedTotal),
                emphasize: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Harga dan durasi akhir ditetapkan backend berdasarkan layanan aktif. '
          'Jadwal dikonfirmasi kembali saat booking dikirim.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.royalNavy),
        ),
        if (_submissionError != null) ...[
          const SizedBox(height: 14),
          _inlineError(_submissionError!),
        ],
      ],
    );
  }

  Widget _summaryHeading(String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: AppColors.oceanBlue,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool emphasize = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.royalNavy),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.midnightNavy,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmBooking() async {
    if (_isSubmitting || _needsReconciliation) {
      return;
    }

    final request = _pendingRequest ?? _buildBookingRequest();
    if (request == null) {
      return;
    }
    setState(() {
      _isSubmitting = true;
      _submissionError = null;
      _pendingRequest = request;
    });

    try {
      if (_submissionMayHaveSucceeded) {
        final existingBooking = await _findBookingForRequest(request);
        if (existingBooking != null) {
          if (!mounted) {
            return;
          }
          setState(() {
            _createdBooking = existingBooking;
            _pendingRequest = null;
            _submissionMayHaveSucceeded = false;
            _needsReconciliation = false;
            _step = 4;
          });
          return;
        }
      }

      final booking = await widget.customerApiClient.createBooking(request);
      if (!mounted) {
        return;
      }
      setState(() {
        _createdBooking = booking;
        _pendingRequest = null;
        _submissionMayHaveSucceeded = false;
        _step = 4;
      });
    } on InvalidAuthSessionException {
      await _redirectToLogin();
    } on CustomerApiException catch (error) {
      if (error.statusCode == 409 && _submissionMayHaveSucceeded) {
        await _reconcileAfterAmbiguousConflict(request);
      } else if (error.statusCode == 400 || error.statusCode == 409) {
        _returnToTimeSelection(error.message);
      } else if (mounted) {
        setState(() {
          _submissionMayHaveSucceeded = true;
          _submissionError =
              '${error.message} Jika mencoba ulang, permintaan yang sama '
              'akan dikirim agar tidak membuat booking berbeda.';
        });
      }
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _submissionMayHaveSucceeded = true;
          _submissionError =
              '${error.message} Anda dapat mencoba ulang permintaan yang sama.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  CreateBookingRequest? _buildBookingRequest() {
    final barber = _selectedBarber;
    final date = _selectedDate;
    final time = _selectedTime;
    if (barber == null ||
        date == null ||
        time == null ||
        _selectedServices.isEmpty) {
      return null;
    }

    return CreateBookingRequest(
      barberId: barber.id,
      startAt: businessTimeInstant(date, time.hour, time.minute),
      items: _selectedServices.values
          .map((service) => BookingItemRequest(serviceId: service.id))
          .toList(growable: false),
    );
  }

  void _returnToTimeSelection(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _pendingRequest = null;
      _submissionMayHaveSucceeded = false;
      _needsReconciliation = false;
      _selectedTime = null;
      _dateTimeError = message;
      _step = 2;
    });
  }

  Future<void> _reconcileAfterAmbiguousConflict(
    CreateBookingRequest request,
  ) async {
    try {
      final details = await _findBookingForRequest(request);
      if (details != null) {
        if (!mounted) {
          return;
        }
        setState(() {
          _createdBooking = details;
          _pendingRequest = null;
          _submissionMayHaveSucceeded = false;
          _needsReconciliation = false;
          _step = 4;
        });
        return;
      }
      _returnToTimeSelection(
        'Jadwal bentrok atau tidak tersedia. Pilih waktu lain.',
      );
    } on InvalidAuthSessionException {
      await _redirectToLogin();
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _needsReconciliation = true;
          _submissionMayHaveSucceeded = true;
          _submissionError =
              'Belum dapat memastikan apakah booking tersimpan. '
              '${error.message} Periksa status booking sebelum mengirim ulang.';
        });
      }
    }
  }

  Future<BookingDetails?> _findBookingForRequest(
    CreateBookingRequest request,
  ) async {
    try {
      final bookings = await widget.customerApiClient.getBookings();
      for (final booking in bookings) {
        if (booking.barberId == request.barberId &&
            booking.startAt.isAtSameMomentAs(request.startAt) &&
            const {
              'pending',
              'confirmed',
              'in_progress',
            }.contains(booking.status)) {
          return await widget.customerApiClient.getBookingDetails(booking.id);
        }
      }
      return null;
    } on CustomerApiException catch (error) {
      throw AuthException(
        'Status booking belum dapat dipastikan. ${error.message}',
      );
    }
  }

  Future<void> _checkBookingStatus() async {
    final request = _pendingRequest;
    if (_isSubmitting || request == null) {
      return;
    }
    setState(() {
      _isSubmitting = true;
      _submissionError = null;
    });
    try {
      await _reconcileAfterAmbiguousConflict(request);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _redirectToLogin() async {
    if (_redirectScheduled) {
      return;
    }
    _redirectScheduled = true;
    try {
      await widget.authService.logout();
    } on AuthException catch (error) {
      _redirectScheduled = false;
      if (mounted) {
        setState(() {
          _submissionError = error.message;
        });
      }
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Widget _buildSuccessStep() {
    final booking = _createdBooking;
    if (booking == null) {
      return _stateMessage(
        icon: Icons.cloud_off_outlined,
        title: 'Konfirmasi booking belum tersedia',
        message: 'Periksa kembali riwayat reservasi Anda.',
      );
    }
    final confirmationMessage = switch (booking.status) {
      'pending' =>
        'Booking menunggu konfirmasi barber. Nomor antrean dan estimasi '
            'waktu belum tersedia sampai booking dikonfirmasi.',
      'confirmed' || 'in_progress' =>
        'Reservasi telah dikonfirmasi. Informasi antrean dan estimasi waktu '
            'dapat dilihat di dashboard.',
      _ => 'Informasi reservasi dapat dilihat kembali di dashboard.',
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 56,
              color: AppColors.oceanBlue,
            ),
            const SizedBox(height: 14),
            Text(
              'Reservasi berhasil dibuat',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.midnightNavy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Kode ${booking.bookingCode}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.royalNavy,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            _schedulePanel(
              child: Column(
                children: [
                  _summaryRow('Status', customerStatusLabel(booking.status)),
                  _summaryRow('Barber', booking.barberName),
                  _summaryRow(
                    'Jadwal',
                    formatCustomerDateTime(booking.startAt),
                  ),
                  _summaryRow(
                    'Layanan',
                    booking.items.length == 1
                        ? '1 layanan'
                        : '${booking.items.length} layanan',
                  ),
                  _summaryRow(
                    'Total',
                    formatCustomerCurrency(booking.totalPrice),
                    emphasize: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              confirmationMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.royalNavy),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inlineError(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.softBlueGrey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.royalNavy,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.midnightNavy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarberOption(Barber barber) {
    final selected = _selectedBarber?.id == barber.id;
    final rating = barber.reviewCount == 0
        ? 'Belum ada ulasan'
        : '${barber.averageRating.toStringAsFixed(1)} · '
              '${barber.reviewCount} ulasan';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? AppColors.softBlueGrey : AppColors.pureWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.oceanBlue : AppColors.softBlueGrey,
          ),
        ),
        child: InkWell(
          key: ValueKey('barber-${barber.id}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => _selectBarber(barber),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.softBlueGrey,
                  foregroundColor: AppColors.midnightNavy,
                  child: Text(customerInitials(barber.fullName)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        barber.fullName,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.midnightNavy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${barber.experienceYears} tahun pengalaman',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.royalNavy),
                      ),
                      Text(
                        rating,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: AppColors.royalNavy),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected
                      ? AppColors.midnightNavy
                      : AppColors.steelBlue,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklySchedule(Barber barber) {
    final future = _scheduleFuture;
    if (future == null) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<BarberWeeklySchedule>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _schedulePanel(
            child: const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.midnightNavy,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(child: Text('Memuat jam kerja mingguan...')),
              ],
            ),
          );
        }
        if (snapshot.hasError) {
          return _schedulePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Jadwal barber belum dapat dimuat.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.midnightNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _errorMessage(snapshot.error),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.royalNavy),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _scheduleFuture = widget.customerApiClient
                          .getBarberSchedules(barber.id);
                    });
                  },
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          );
        }

        final weeklySchedule = snapshot.data!;
        final availableSchedules = weeklySchedule.schedules
            .where(
              (schedule) =>
                  schedule.isAvailable && schedule.hasBookableBusinessHours,
            )
            .toList(growable: false);
        final isBarberAvailable = weeklySchedule.barberIsAvailable;
        if (!isBarberAvailable || availableSchedules.isEmpty) {
          return _schedulePanel(
            child: _scheduleEmptyMessage(
              isBarberAvailable
                  ? 'Belum ada jam kerja mingguan yang tersedia.'
                  : 'Barber ini saat ini tidak tersedia.',
            ),
          );
        }

        return _schedulePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Jam kerja mingguan',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.midnightNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Jadwal rutin ini bukan konfirmasi slot kosong.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.royalNavy),
              ),
              const SizedBox(height: 10),
              ...availableSchedules.map(_buildScheduleRow),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScheduleRow(BarberSchedule schedule) {
    final day =
        schedule.dayOfWeek >= 0 && schedule.dayOfWeek < _weekdayNames.length
        ? _weekdayNames[schedule.dayOfWeek]
        : 'Hari tidak diketahui';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              day,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.midnightNavy,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '${_displayMinuteOfDay(schedule.bookableStartMinute)} – '
            '${_displayMinuteOfDay(schedule.bookableEndMinute)}',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.royalNavy),
          ),
        ],
      ),
    );
  }

  String _displayMinuteOfDay(int minuteOfDay) {
    final hour = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
    final minute = (minuteOfDay % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Widget _scheduleEmptyMessage(String message) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jam kerja mingguan',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: AppColors.midnightNavy,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          message,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.royalNavy),
        ),
        const SizedBox(height: 5),
        Text(
          'Jadwal rutin bukan konfirmasi slot kosong.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.royalNavy),
        ),
      ],
    );
  }

  Widget _schedulePanel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.softBlueGrey),
      ),
      child: child,
    );
  }

  Widget _buildFooter() {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.pureWhite,
          border: Border(top: BorderSide(color: AppColors.softBlueGrey)),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: switch (_step) {
                0 => _buildServicesFooter(),
                1 => _buildBarberFooter(),
                2 => _buildDateTimeFooter(),
                3 => _buildSummaryFooter(),
                _ => _buildSuccessFooter(),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildServicesFooter() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_selectedServices.length} layanan dipilih',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.royalNavy,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: _isBarberPinned
              ? 'Lanjut dengan barber pilihan'
              : 'Lanjut pilih barber',
          onPressed: _selectedServices.isEmpty ? null : _continueToBarbers,
        ),
      ],
    );
  }

  Widget _buildBarberFooter() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _isChangingBarber
              ? 'Pilih barber pengganti yang dapat mengerjakan layanan dipilih.'
              : _isBarberPinned
              ? 'Reservasi tetap menggunakan ${_selectedBarber?.fullName ?? 'barber pilihan'}.'
              : _selectedBarber == null
              ? 'Pilih barber untuk melihat jadwal dan melanjutkan.'
              : 'Jadwal mingguan belum menjamin slot kosong.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.royalNavy),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: _isBarberPinned && !_isChangingBarber
              ? 'Lanjut dengan barber pilihan'
              : 'Lanjut pilih tanggal & jam',
          onPressed:
              _selectedBarber == null ||
                  _isCheckingBarberAvailability ||
                  _isChangingBarber
              ? null
              : _continueToDateTime,
        ),
      ],
    );
  }

  Widget _buildDateTimeFooter() {
    final canContinue =
        _selectedDate != null &&
        _selectedTime != null &&
        _dateAvailabilityVerified &&
        !_isCheckingBarberAvailability &&
        !_needsReconciliation;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _selectedDate == null || _selectedTime == null
              ? 'Pilih tanggal dan jam kerja yang sesuai.'
              : '${_formatDate(_selectedDate!)} · '
                    '${_formatTime(_selectedTime!)}',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.royalNavy),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: 'Lihat ringkasan',
          onPressed: canContinue ? _continueToSummary : null,
        ),
      ],
    );
  }

  Widget _buildSummaryFooter() {
    final label = _needsReconciliation
        ? (_isSubmitting ? 'Memeriksa status...' : 'Periksa status booking')
        : _isSubmitting
        ? 'Mengirim...'
        : _submissionMayHaveSucceeded
        ? 'Periksa dan coba ulang'
        : 'Konfirmasi reservasi';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_needsReconciliation) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Estimasi $_estimatedDurationMinutes menit',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.royalNavy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                formatCustomerCurrency(_estimatedTotal),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.midnightNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        AppButton(
          label: label,
          isLoading: _isSubmitting,
          onPressed: _isSubmitting
              ? null
              : _needsReconciliation
              ? _checkBookingStatus
              : _confirmBooking,
        ),
      ],
    );
  }

  Widget _buildSuccessFooter() {
    return AppButton(label: 'Kembali ke dashboard', onPressed: _leaveFlow);
  }

  void _leaveFlow() {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.session, (_) => false);
  }

  Widget _stateMessage({
    required IconData icon,
    required String title,
    required String message,
    bool isLoading = false,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              const CircularProgressIndicator(color: AppColors.midnightNavy)
            else
              Icon(icon, size: 40, color: AppColors.oceanBlue),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.midnightNavy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.royalNavy),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }

  String _errorMessage(Object? error) {
    return error is AuthException
        ? error.message
        : 'Terjadi kendala saat mengambil data. Coba lagi.';
  }
}
