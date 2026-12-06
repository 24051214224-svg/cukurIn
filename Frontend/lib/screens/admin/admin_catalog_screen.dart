import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../models/admin_barber.dart';
import '../../models/barber_service.dart';
import '../../models/barber_schedule.dart';
import '../../models/service_item.dart';
import '../../services/auth_exception.dart';
import '../../services/customer_api_client.dart';
import '../../widgets/app_status_badge.dart';

class AdminCatalogScreen extends StatefulWidget {
  const AdminCatalogScreen({super.key, required this.apiClient});

  final CustomerApiClient apiClient;

  @override
  State<AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends State<AdminCatalogScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<AdminBarber> _barbers = const [];
  Map<String, String> _barberPhotos = const {};
  List<ServiceItem> _services = const [];
  bool _isLoadingBarbers = true;
  bool _isLoadingServices = true;
  bool _isSavingBarber = false;
  bool _isSavingService = false;
  String? _barberError;
  String? _barberPhotoError;
  String? _serviceError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadBarbers();
    _loadServices();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadBarbers() async {
    setState(() {
      _isLoadingBarbers = true;
      _barberError = null;
    });
    try {
      final barbers = await widget.apiClient.getAdminBarbers();
      var photos = <String, String>{};
      String? photoError;
      try {
        final publicBarbers = await widget.apiClient.getAvailableBarbers();
        photos = {
          for (final barber in publicBarbers)
            if (barber.profilePhotoUrl != null)
              barber.id: barber.profilePhotoUrl!,
        };
      } on AuthException catch (error) {
        photoError = error.message;
      } catch (_) {
        photoError = 'Foto profil barber gagal dimuat.';
      }
      if (!mounted) return;
      setState(() {
        _barbers = barbers;
        _barberPhotos = photos;
        _barberPhotoError = photoError;
        _isLoadingBarbers = false;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _barberError = error.message;
        _isLoadingBarbers = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _barberError = 'Daftar barber gagal dimuat. Silakan coba lagi.';
        _isLoadingBarbers = false;
      });
    }
  }

  Future<void> _loadServices() async {
    setState(() {
      _isLoadingServices = true;
      _serviceError = null;
    });
    try {
      final services = await widget.apiClient.getServices();
      if (!mounted) return;
      setState(() {
        _services = services;
        _isLoadingServices = false;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _serviceError = error.message;
        _isLoadingServices = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _serviceError = 'Daftar layanan gagal dimuat. Silakan coba lagi.';
        _isLoadingServices = false;
      });
    }
  }

  Future<void> _editBarber([AdminBarber? barber]) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _BarberFormDialog(barber: barber),
    );
    if (payload == null) return;

    setState(() => _isSavingBarber = true);
    try {
      if (barber == null) {
        await widget.apiClient.createBarber(payload);
      } else {
        await widget.apiClient.updateBarber(barber.id, payload);
      }
      if (!mounted) return;
      _showMessage(
        barber == null
            ? 'Barber berhasil ditambahkan.'
            : 'Data barber berhasil diperbarui.',
      );
      await _loadBarbers();
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Perubahan barber gagal disimpan.');
    } finally {
      if (mounted) setState(() => _isSavingBarber = false);
    }
  }

  Future<void> _deactivateBarber(AdminBarber barber) async {
    final confirmed = await _confirm(
      title: 'Nonaktifkan barber?',
      message: 'Akun ${barber.fullName} tidak lagi dapat menerima reservasi.',
      confirmLabel: 'Nonaktifkan',
    );
    if (!confirmed) return;

    setState(() => _isSavingBarber = true);
    try {
      await widget.apiClient.deactivateBarber(barber.id);
      if (!mounted) return;
      _showMessage('Barber berhasil dinonaktifkan.');
      await _loadBarbers();
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Barber gagal dinonaktifkan.');
    } finally {
      if (mounted) setState(() => _isSavingBarber = false);
    }
  }

  Future<void> _activateBarber(AdminBarber barber) async {
    setState(() => _isSavingBarber = true);
    try {
      await widget.apiClient.updateBarber(barber.id, {'is_active': true});
      if (!mounted) return;
      _showMessage('Akun barber berhasil diaktifkan.');
      await _loadBarbers();
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Akun barber gagal diaktifkan.');
    } finally {
      if (mounted) setState(() => _isSavingBarber = false);
    }
  }

  Future<void> _manageBarberServices(AdminBarber barber) async {
    if (_isLoadingServices) {
      await _loadServices();
    }
    if (!mounted) return;
    if (_serviceError != null) {
      _showMessage(_serviceError!);
      return;
    }

    final List<BarberService> assignments;
    try {
      assignments = await widget.apiClient.getBarberServices(barber.id);
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
      return;
    } catch (_) {
      if (mounted) _showMessage('Layanan barber gagal dimuat.');
      return;
    }
    if (!mounted) return;

    final selectedIds = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _BarberServicesDialog(
        barber: barber,
        services: _services,
        assignments: assignments,
      ),
    );
    if (selectedIds == null) return;

    final currentIds = assignments.map((service) => service.id).toSet();
    final additions = selectedIds.difference(currentIds);
    final removals = currentIds.difference(selectedIds);
    if (additions.isEmpty && removals.isEmpty) return;

    setState(() => _isSavingBarber = true);
    try {
      for (final serviceId in removals) {
        await widget.apiClient.removeServiceFromBarber(barber.id, serviceId);
      }
      for (final serviceId in additions) {
        await widget.apiClient.assignServiceToBarber(barber.id, serviceId);
      }
      if (!mounted) return;
      _showMessage('Layanan barber berhasil diperbarui.');
    } on AuthException catch (error) {
      if (mounted) {
        _showMessage(
          '${error.message} Buka kembali pengaturan layanan untuk memuat status terbaru.',
        );
      }
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Perubahan layanan barber gagal disimpan sepenuhnya. Buka kembali pengaturan untuk memuat status terbaru.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingBarber = false);
    }
  }

  Future<void> _manageBarberSchedule(AdminBarber barber) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _BarberScheduleDialog(apiClient: widget.apiClient, barber: barber),
    );
    if (saved == true && mounted) {
      _showMessage('Jadwal barber berhasil diperbarui.');
    }
  }

  Future<void> _editService([ServiceItem? service]) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ServiceFormDialog(service: service),
    );
    if (payload == null) return;

    setState(() => _isSavingService = true);
    try {
      if (service == null) {
        await widget.apiClient.createService(payload);
      } else {
        await widget.apiClient.updateService(service.id, payload);
      }
      if (!mounted) return;
      _showMessage(
        service == null
            ? 'Layanan berhasil ditambahkan.'
            : 'Layanan berhasil diperbarui.',
      );
      await _loadServices();
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Perubahan layanan gagal disimpan.');
    } finally {
      if (mounted) setState(() => _isSavingService = false);
    }
  }

  Future<void> _deactivateService(ServiceItem service) async {
    final confirmed = await _confirm(
      title: 'Nonaktifkan layanan?',
      message: '“${service.name}” tidak lagi tersedia untuk reservasi baru.',
      confirmLabel: 'Nonaktifkan',
    );
    if (!confirmed) return;

    setState(() => _isSavingService = true);
    try {
      await widget.apiClient.deactivateService(service.id);
      if (!mounted) return;
      _showMessage('Layanan berhasil dinonaktifkan.');
      await _loadServices();
    } on AuthException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Layanan gagal dinonaktifkan.');
    } finally {
      if (mounted) setState(() => _isSavingService = false);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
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
        ) ??
        false;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.coolGrey,
      appBar: AppBar(
        title: const Text('Barber & Layanan'),
        backgroundColor: AppColors.pureWhite,
        foregroundColor: AppColors.midnightNavy,
        actions: [
          IconButton(
            onPressed: () {
              _loadBarbers();
              _loadServices();
            },
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.midnightNavy,
          unselectedLabelColor: AppColors.royalNavy,
          indicatorColor: AppColors.oceanBlue,
          tabs: const [
            Tab(text: 'Barber'),
            Tab(text: 'Layanan'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildBarbers(), _buildServices()],
      ),
    );
  }

  Widget _buildBarbers() {
    return RefreshIndicator(
      onRefresh: _loadBarbers,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _isSavingBarber ? null : () => _editBarber(),
              icon: const Icon(Icons.person_add_alt_1, size: 18),
              label: const Text('Tambah barber'),
            ),
          ),
          const SizedBox(height: 12),
          if (_isLoadingBarbers)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_barberError != null)
            _LoadError(message: _barberError!, onRetry: _loadBarbers)
          else if (_barbers.isEmpty)
            const _EmptyState(message: 'Belum ada data barber.')
          else ...[
            if (_barberPhotoError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Foto profil tidak tersedia saat ini; avatar inisial tetap ditampilkan.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ),
            for (final barber in _barbers)
              _BarberCard(
                barber: barber,
                photoUrl: _barberPhotos[barber.id],
                busy: _isSavingBarber,
                onEdit: () => _editBarber(barber),
                onDeactivate: () => _deactivateBarber(barber),
                onActivate: () => _activateBarber(barber),
                onManageServices: () => _manageBarberServices(barber),
                onManageSchedule: () => _manageBarberSchedule(barber),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildServices() {
    return RefreshIndicator(
      onRefresh: _loadServices,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _isSavingService ? null : () => _editService(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah layanan'),
            ),
          ),
          const SizedBox(height: 12),
          if (_isLoadingServices)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_serviceError != null)
            _LoadError(message: _serviceError!, onRetry: _loadServices)
          else if (_services.isEmpty)
            const _EmptyState(message: 'Belum ada layanan aktif.')
          else
            for (final service in _services)
              _ServiceCard(
                service: service,
                busy: _isSavingService,
                onEdit: () => _editService(service),
                onDeactivate: () => _deactivateService(service),
              ),
        ],
      ),
    );
  }
}

class _BarberCard extends StatelessWidget {
  const _BarberCard({
    required this.barber,
    required this.photoUrl,
    required this.busy,
    required this.onEdit,
    required this.onDeactivate,
    required this.onActivate,
    required this.onManageServices,
    required this.onManageSchedule,
  });

  final AdminBarber barber;
  final String? photoUrl;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDeactivate;
  final VoidCallback onActivate;
  final VoidCallback onManageServices;
  final VoidCallback onManageSchedule;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.pureWhite,
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.softBlueGrey,
                    foregroundColor: AppColors.deepNavy,
                    child: photoUrl == null
                        ? Text(
                            _barberInitials(barber.fullName),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          )
                        : ClipOval(
                            child: Image.network(
                              photoUrl!,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  _barberInitials(barber.fullName),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: AppSpacing.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          barber.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.deepNavy,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.space4),
                        Text(
                          '${barber.experienceYears} tahun pengalaman',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.space12),
              Wrap(
                spacing: AppSpacing.space8,
                runSpacing: AppSpacing.space8,
                children: [
                  AppStatusBadge.forStatus(
                    status: barber.isActive ? 'active' : 'inactive',
                    label: barber.isActive ? 'Akun aktif' : 'Akun nonaktif',
                  ),
                  AppStatusBadge.forStatus(
                    status: barber.isActive && barber.isAvailable
                        ? 'available'
                        : 'unavailable',
                    label: barber.isActive && barber.isAvailable
                        ? 'Menerima reservasi'
                        : 'Tidak menerima reservasi',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.space12),
              _BarberContactLine(
                icon: Icons.email_outlined,
                label: barber.email,
              ),
              const SizedBox(height: AppSpacing.space4),
              _BarberContactLine(
                icon: Icons.phone_outlined,
                label: barber.phoneNumber,
              ),
              if (barber.bio?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.space12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.space12),
                  decoration: BoxDecoration(
                    color: AppColors.warmIvory,
                    borderRadius: BorderRadius.circular(AppRadii.button),
                  ),
                  child: Text(
                    barber.bio!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.space16),
              Wrap(
                spacing: AppSpacing.space8,
                runSpacing: AppSpacing.space8,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : onManageServices,
                    icon: const Icon(Icons.content_cut_outlined, size: 18),
                    label: const Text('Atur layanan'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : onManageSchedule,
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
                    label: const Text('Jadwal'),
                  ),
                  if (barber.isActive)
                    TextButton.icon(
                      onPressed: busy ? null : onDeactivate,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                      icon: const Icon(Icons.person_off_outlined, size: 18),
                      label: const Text('Nonaktifkan'),
                    )
                  else
                    TextButton.icon(
                      onPressed: busy ? null : onActivate,
                      icon: const Icon(Icons.person_outline, size: 18),
                      label: const Text('Aktifkan'),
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
      ),
    );
  }
}

class _BarberContactLine extends StatelessWidget {
  const _BarberContactLine({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppColors.oceanBlue),
        const SizedBox(width: AppSpacing.space8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

String _barberInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return '?';
  if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
  return '${words.first.substring(0, 1)}${words[1].substring(0, 1)}'
      .toUpperCase();
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.busy,
    required this.onEdit,
    required this.onDeactivate,
  });

  final ServiceItem service;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDeactivate;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.pureWhite,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              service.name,
              style: const TextStyle(
                color: AppColors.midnightNavy,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            if (service.description?.isNotEmpty == true) ...[
              const SizedBox(height: 4),
              Text(service.description!),
            ],
            const SizedBox(height: 8),
            Text(
              '${_formatCurrency(service.price)} · ${service.durationMinutes} menit',
              style: const TextStyle(
                color: AppColors.royalNavy,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  onPressed: busy ? null : onDeactivate,
                  icon: const Icon(Icons.block_outlined, size: 18),
                  label: const Text('Nonaktifkan'),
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

class _BarberServicesDialog extends StatefulWidget {
  const _BarberServicesDialog({
    required this.barber,
    required this.services,
    required this.assignments,
  });

  final AdminBarber barber;
  final List<ServiceItem> services;
  final List<BarberService> assignments;

  @override
  State<_BarberServicesDialog> createState() => _BarberServicesDialogState();
}

class _BarberServicesDialogState extends State<_BarberServicesDialog> {
  late final Set<String> _selectedIds;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.assignments.map((service) => service.id).toSet();
  }

  void _setSelected(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final inactiveAssignments = widget.assignments
        .where((service) => !service.isActive)
        .toList(growable: false);
    return AlertDialog(
      title: Text('Layanan ${widget.barber.fullName}'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pilih semua layanan yang dapat dikerjakan barber.'),
              const SizedBox(height: 8),
              if (widget.services.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Belum ada layanan aktif untuk dipilih.'),
                )
              else
                for (final service in widget.services)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _selectedIds.contains(service.id),
                    title: Text(service.name),
                    subtitle: Text(
                      '${_formatCurrency(service.price)} · ${service.durationMinutes} menit',
                    ),
                    onChanged: (value) =>
                        _setSelected(service.id, value ?? false),
                  ),
              if (inactiveAssignments.isNotEmpty) ...[
                const Divider(height: 24),
                const Text(
                  'Relasi layanan nonaktif',
                  style: TextStyle(
                    color: AppColors.midnightNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (final service in inactiveAssignments)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _selectedIds.contains(service.id),
                    title: Text(service.name),
                    subtitle: Text(
                      'Nonaktif · ${_formatCurrency(service.price)} · ${service.durationMinutes} menit',
                    ),
                    onChanged: (value) =>
                        _setSelected(service.id, value ?? false),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selectedIds),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(28),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.royalNavy),
    ),
  );
}

class _BarberScheduleDialog extends StatefulWidget {
  const _BarberScheduleDialog({required this.apiClient, required this.barber});

  final CustomerApiClient apiClient;
  final AdminBarber barber;

  @override
  State<_BarberScheduleDialog> createState() => _BarberScheduleDialogState();
}

class _BarberScheduleDialogState extends State<_BarberScheduleDialog> {
  static const _weekdayNames = [
    'Minggu',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

  late Future<BarberWeeklySchedule> _scheduleFuture;
  bool _isSaving = false;
  bool _hasChanges = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scheduleFuture = widget.apiClient.getBarberSchedules(widget.barber.id);
  }

  Future<void> _reload() async {
    final future = widget.apiClient.getBarberSchedules(widget.barber.id);
    setState(() {
      _scheduleFuture = future;
      _error = null;
    });
    try {
      await future;
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Jadwal barber gagal dimuat. Silakan coba lagi.',
        );
      }
    }
  }

  Future<void> _editSchedule([BarberSchedule? schedule, int? dayOfWeek]) async {
    final draft = await showDialog<_BarberScheduleDraft>(
      context: context,
      builder: (_) => _BarberScheduleEditorDialog(
        schedule: schedule,
        initialDayOfWeek: dayOfWeek,
      ),
    );
    if (draft == null || !mounted) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      if (schedule == null) {
        await widget.apiClient.createBarberSchedule(
          widget.barber.id,
          dayOfWeek: draft.dayOfWeek,
          startTime: draft.startTime,
          endTime: draft.endTime,
        );
      } else {
        await widget.apiClient.updateBarberSchedule(
          widget.barber.id,
          schedule.id,
          dayOfWeek: draft.dayOfWeek,
          startTime: draft.startTime,
          endTime: draft.endTime,
          isAvailable: draft.isAvailable,
        );
      }
      if (!mounted) return;
      setState(() {
        _hasChanges = true;
        _isSaving = false;
        _scheduleFuture = widget.apiClient.getBarberSchedules(widget.barber.id);
      });
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isSaving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Jadwal gagal disimpan. Silakan coba lagi.';
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _setDayAvailability(
    int dayOfWeek,
    List<BarberSchedule> schedules,
    bool isAvailable,
  ) async {
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      if (schedules.isEmpty) {
        await widget.apiClient.createBarberSchedule(
          widget.barber.id,
          dayOfWeek: dayOfWeek,
          startTime: '12:00',
          endTime: '18:00',
        );
      } else {
        for (final schedule in schedules) {
          await widget.apiClient.updateBarberSchedule(
            widget.barber.id,
            schedule.id,
            dayOfWeek: schedule.dayOfWeek,
            startTime: _formatScheduleTime(schedule.startTime),
            endTime: _formatScheduleTime(schedule.endTime),
            isAvailable: isAvailable,
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _hasChanges = true;
        _isSaving = false;
        _scheduleFuture = widget.apiClient.getBarberSchedules(widget.barber.id);
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isSaving = false;
        _scheduleFuture = widget.apiClient.getBarberSchedules(widget.barber.id);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Status hari kerja gagal diperbarui. Silakan coba lagi.';
        _isSaving = false;
        _scheduleFuture = widget.apiClient.getBarberSchedules(widget.barber.id);
      });
    }
  }

  Future<void> _deleteSchedule(BarberSchedule schedule) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Hapus jadwal?'),
            content: Text(
              'Jadwal ${_weekdayNames[schedule.dayOfWeek]} '
              '${_formatScheduleTime(schedule.startTime)}–'
              '${_formatScheduleTime(schedule.endTime)} akan dihapus.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Kembali'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.apiClient.deleteBarberSchedule(
        widget.barber.id,
        schedule.id,
      );
      if (!mounted) return;
      setState(() {
        _hasChanges = true;
        _isSaving = false;
        _scheduleFuture = widget.apiClient.getBarberSchedules(widget.barber.id);
      });
    } on AuthException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _isSaving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Jadwal gagal dihapus. Silakan coba lagi.';
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Jadwal ${widget.barber.fullName}'),
      content: SizedBox(
        width: 520,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.65,
          ),
          child: FutureBuilder<BarberWeeklySchedule>(
            future: _scheduleFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.midnightNavy,
                  ),
                );
              }
              if (snapshot.hasError) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error ?? 'Jadwal barber gagal dimuat.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _isSaving ? null : _reload,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                );
              }

              final schedulesByDay = <int, List<BarberSchedule>>{
                for (var day = 0; day < _weekdayNames.length; day++)
                  day: snapshot.data!.schedules
                      .where((schedule) => schedule.dayOfWeek == day)
                      .toList(growable: false),
              };
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Atur hari dan jam kerja yang berulang setiap minggu.',
                    ),
                    const SizedBox(height: 10),
                    if (_error != null) ...[
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 8),
                    ],
                    if (_isSaving) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    for (final day in _weekdayOrder)
                      _buildWeekdayCard(day, schedulesByDay[day]!),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving
              ? null
              : () => Navigator.pop(context, _hasChanges),
          child: const Text('Tutup'),
        ),
      ],
    );
  }

  Widget _buildWeekdayCard(int day, List<BarberSchedule> schedules) {
    final isAvailable = schedules.any((schedule) => schedule.isAvailable);
    final activeSchedules = schedules
        .where((schedule) => schedule.isAvailable)
        .toList(growable: false);
    return Card(
      color: isAvailable ? AppColors.pureWhite : AppColors.softBlueGrey,
      margin: const EdgeInsets.only(top: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isAvailable ? AppColors.border : AppColors.dustyBlue,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _weekdayNames[day],
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                isAvailable
                    ? '${activeSchedules.length} rentang jam kerja'
                    : 'Hari libur',
                style: TextStyle(
                  color: isAvailable
                      ? AppColors.textSecondary
                      : AppColors.deepNavy,
                  fontWeight: isAvailable ? FontWeight.normal : FontWeight.w600,
                ),
              ),
              value: isAvailable,
              onChanged: _isSaving
                  ? null
                  : (value) => _setDayAvailability(day, schedules, value),
              activeThumbColor: AppColors.oceanBlue,
            ),
            for (final schedule in schedules)
              if (schedule.isAvailable)
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.access_time,
                        size: 18,
                        color: AppColors.oceanBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_formatScheduleTime(schedule.startTime)}–'
                          '${_formatScheduleTime(schedule.endTime)}',
                          style: const TextStyle(
                            color: AppColors.deepNavy,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit jam ${_weekdayNames[day]}',
                        onPressed: _isSaving
                            ? null
                            : () => _editSchedule(schedule),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Hapus jadwal ${_weekdayNames[day]}',
                        onPressed: _isSaving
                            ? null
                            : () => _deleteSchedule(schedule),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
            if (schedules.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _isSaving ? null : () => _editSchedule(null, day),
                  icon: const Icon(Icons.access_time, size: 18),
                  label: const Text('Atur jam kerja'),
                ),
              ),
            if (schedules.isNotEmpty && activeSchedules.isEmpty)
              const Padding(
                padding: EdgeInsets.only(left: 8, bottom: 4),
                child: Text(
                  'Semua rentang kerja dinonaktifkan',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BarberScheduleDraft {
  const _BarberScheduleDraft({
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.isAvailable,
  });

  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final bool isAvailable;
}

class _BarberScheduleEditorDialog extends StatefulWidget {
  const _BarberScheduleEditorDialog({this.schedule, this.initialDayOfWeek});

  final BarberSchedule? schedule;
  final int? initialDayOfWeek;

  @override
  State<_BarberScheduleEditorDialog> createState() =>
      _BarberScheduleEditorDialogState();
}

class _BarberScheduleEditorDialogState
    extends State<_BarberScheduleEditorDialog> {
  static const _weekdayNames = [
    'Minggu',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

  late int _dayOfWeek;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late bool _isAvailable;
  String? _error;

  @override
  void initState() {
    super.initState();
    final schedule = widget.schedule;
    _dayOfWeek = schedule?.dayOfWeek ?? widget.initialDayOfWeek ?? 1;
    _startTime = _parseScheduleTime(schedule?.startTime ?? '12:00');
    _endTime = _parseScheduleTime(schedule?.endTime ?? '18:00');
    _isAvailable = schedule?.isAvailable ?? true;
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay initialTime) {
    return showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
  }

  void _submit() {
    final startMinute = _startTime.hour * 60 + _startTime.minute;
    final endMinute = _endTime.hour * 60 + _endTime.minute;
    if (startMinute < 12 * 60 ||
        endMinute > 22 * 60 ||
        endMinute <= startMinute) {
      setState(() {
        _error = 'Jadwal harus berada pada pukul 12.00–22.00 dan jam selesai harus setelah jam mulai.';
      });
      return;
    }

    Navigator.pop(
      context,
      _BarberScheduleDraft(
        dayOfWeek: _dayOfWeek,
        startTime: _formatScheduleTimeOfDay(_startTime),
        endTime: _formatScheduleTimeOfDay(_endTime),
        isAvailable: _isAvailable,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.schedule != null;
    return AlertDialog(
      title: Text(editing ? 'Edit jadwal kerja' : 'Tambah jadwal kerja'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _dayOfWeek,
              decoration: const InputDecoration(labelText: 'Hari kerja'),
              items: [
                for (final day in _weekdayOrder)
                  DropdownMenuItem(value: day, child: Text(_weekdayNames[day])),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _dayOfWeek = value);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await _pickTime(_startTime);
                if (picked != null && mounted) {
                  setState(() => _startTime = picked);
                }
              },
              icon: const Icon(Icons.access_time),
              label: Text('Jam mulai ${_formatScheduleTimeOfDay(_startTime)}'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await _pickTime(_endTime);
                if (picked != null && mounted) {
                  setState(() => _endTime = picked);
                }
              },
              icon: const Icon(Icons.access_time),
              label: Text('Jam selesai ${_formatScheduleTimeOfDay(_endTime)}'),
            ),
            if (editing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Jadwal aktif'),
                value: _isAvailable,
                onChanged: (value) => setState(() => _isAvailable = value),
                activeThumbColor: AppColors.oceanBlue,
              )
            else
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Jam kerja harus berada antara 12.00–22.00.'),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(editing ? 'Simpan' : 'Tambah'),
        ),
      ],
    );
  }
}

TimeOfDay _parseScheduleTime(String value) {
  final parts = value.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

String _formatScheduleTime(String value) => value.substring(0, 5);

String _formatScheduleTimeOfDay(TimeOfDay value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';

const _weekdayOrder = [1, 2, 3, 4, 5, 6, 0];

class _BarberFormDialog extends StatefulWidget {
  const _BarberFormDialog({this.barber});

  final AdminBarber? barber;

  @override
  State<_BarberFormDialog> createState() => _BarberFormDialogState();
}

class _BarberFormDialogState extends State<_BarberFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _passwordController;
  late final TextEditingController _bioController;
  late final TextEditingController _experienceController;
  late bool _isAvailable;

  @override
  void initState() {
    super.initState();
    final barber = widget.barber;
    _nameController = TextEditingController(text: barber?.fullName);
    _emailController = TextEditingController(text: barber?.email);
    _phoneController = TextEditingController(text: barber?.phoneNumber);
    _passwordController = TextEditingController();
    _bioController = TextEditingController(text: barber?.bio);
    _experienceController = TextEditingController(
      text: '${barber?.experienceYears ?? 0}',
    );
    _isAvailable = barber?.isAvailable ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _bioController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final payload = <String, dynamic>{
      'full_name': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'phone_number': _phoneController.text.trim(),
      'bio': _bioController.text.trim().isEmpty
          ? null
          : _bioController.text.trim(),
      'experience_years': int.parse(_experienceController.text.trim()),
      'is_available': _isAvailable,
    };
    if (widget.barber == null || _passwordController.text.isNotEmpty) {
      payload['password'] = _passwordController.text;
    }
    Navigator.pop(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.barber != null;
    return AlertDialog(
      title: Text(isEditing ? 'Edit barber' : 'Tambah barber'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _formField(
                  controller: _nameController,
                  label: 'Nama lengkap',
                  validator: (value) => (value?.trim().length ?? 0) < 3
                      ? 'Nama minimal 3 karakter.'
                      : null,
                ),
                _formField(
                  controller: _emailController,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) => value == null || !value.contains('@')
                      ? 'Masukkan email yang valid.'
                      : null,
                ),
                _formField(
                  controller: _phoneController,
                  label: 'Nomor telepon',
                  keyboardType: TextInputType.phone,
                  validator: (value) => (value?.trim().length ?? 0) < 10
                      ? 'Nomor telepon minimal 10 karakter.'
                      : null,
                ),
                _formField(
                  controller: _passwordController,
                  label: isEditing
                      ? 'Password baru (opsional)'
                      : 'Password awal',
                  obscureText: true,
                  validator: (value) {
                    if (!isEditing && (value?.length ?? 0) < 8) {
                      return 'Password minimal 8 karakter.';
                    }
                    if (value != null && value.isNotEmpty && value.length < 8) {
                      return 'Password minimal 8 karakter.';
                    }
                    return null;
                  },
                ),
                _formField(
                  controller: _experienceController,
                  label: 'Pengalaman (tahun)',
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final years = int.tryParse(value ?? '');
                    return years == null || years < 0
                        ? 'Masukkan angka 0 atau lebih.'
                        : null;
                  },
                ),
                _formField(
                  controller: _bioController,
                  label: 'Bio (opsional)',
                  maxLines: 3,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tersedia untuk reservasi'),
                  value: _isAvailable,
                  onChanged: (value) => setState(() => _isAvailable = value),
                  activeThumbColor: AppColors.oceanBlue,
                ),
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
          onPressed: _submit,
          child: Text(isEditing ? 'Simpan' : 'Tambah'),
        ),
      ],
    );
  }
}

class _ServiceFormDialog extends StatefulWidget {
  const _ServiceFormDialog({this.service});

  final ServiceItem? service;

  @override
  State<_ServiceFormDialog> createState() => _ServiceFormDialogState();
}

class _ServiceFormDialogState extends State<_ServiceFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _durationController;

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    _nameController = TextEditingController(text: service?.name);
    _descriptionController = TextEditingController(text: service?.description);
    _priceController = TextEditingController(
      text: service == null
          ? ''
          : service.price.toStringAsFixed(
              service.price == service.price.roundToDouble() ? 0 : 2,
            ),
    );
    _durationController = TextEditingController(
      text: service == null ? '' : '${service.durationMinutes}',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, <String, dynamic>{
      'service_name': _nameController.text.trim(),
      'description': _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      'price': double.parse(_priceController.text.trim()),
      'duration_minutes': int.parse(_durationController.text.trim()),
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.service != null;
    return AlertDialog(
      title: Text(isEditing ? 'Edit layanan' : 'Tambah layanan'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _formField(
                  controller: _nameController,
                  label: 'Nama layanan',
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Nama layanan wajib diisi.'
                      : null,
                ),
                _formField(
                  controller: _descriptionController,
                  label: 'Deskripsi (opsional)',
                  maxLines: 3,
                ),
                _formField(
                  controller: _priceController,
                  label: 'Harga (Rp)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final price = double.tryParse(value ?? '');
                    return price == null || price < 0
                        ? 'Masukkan harga 0 atau lebih.'
                        : null;
                  },
                ),
                _formField(
                  controller: _durationController,
                  label: 'Estimasi durasi (menit)',
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final duration = int.tryParse(value ?? '');
                    return duration == null || duration <= 0
                        ? 'Durasi harus lebih dari 0 menit.'
                        : null;
                  },
                ),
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
          onPressed: _submit,
          child: Text(isEditing ? 'Simpan' : 'Tambah'),
        ),
      ],
    );
  }
}

Widget _formField({
  required TextEditingController controller,
  required String label,
  String? Function(String?)? validator,
  TextInputType? keyboardType,
  bool obscureText = false,
  int maxLines = 1,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      validator: validator,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLines: obscureText ? 1 : maxLines,
      autovalidateMode: AutovalidateMode.onUserInteraction,
    ),
  );
}

String _formatCurrency(double value) {
  final places = value == value.roundToDouble() ? 0 : 2;
  final parts = value.toStringAsFixed(places).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return parts.length == 1 ? 'Rp $whole' : 'Rp $whole,${parts.last}';
}
