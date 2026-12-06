import 'dart:async';

import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/formatters/customer_formatters.dart';
import '../core/theme/app_design_tokens.dart';
import '../models/service_item.dart';

class CustomerServiceCarousel extends StatefulWidget {
  const CustomerServiceCarousel({
    super.key,
    required this.services,
    required this.viewportFraction,
    required this.isAutoScrollActive,
    required this.onBook,
  });

  final List<ServiceItem> services;
  final double viewportFraction;
  final bool isAutoScrollActive;
  final VoidCallback onBook;

  @override
  State<CustomerServiceCarousel> createState() =>
      _CustomerServiceCarouselState();
}

class _CustomerServiceCarouselState extends State<CustomerServiceCarousel> {
  late PageController _controller;
  Timer? _autoScrollTimer;
  int _currentPage = 0;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: widget.viewportFraction);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.of(context).disableAnimations;
    _syncAutoScroll();
  }

  @override
  void didUpdateWidget(covariant CustomerServiceCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewportFraction != widget.viewportFraction) {
      final oldController = _controller;
      _controller = PageController(
        viewportFraction: widget.viewportFraction,
        initialPage: _currentPage,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldController.dispose();
      });
    }
    if (oldWidget.isAutoScrollActive != widget.isAutoScrollActive ||
        oldWidget.services.length != widget.services.length) {
      _syncAutoScroll();
    }
  }

  bool get _canAutoScroll =>
      widget.isAutoScrollActive &&
      !_disableAnimations &&
      widget.services.length > 1;

  void _syncAutoScroll() {
    if (!_canAutoScroll) {
      _autoScrollTimer?.cancel();
      _autoScrollTimer = null;
      return;
    }
    _autoScrollTimer ??= Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_canAutoScroll || !_controller.hasClients) return;
      final nextPage = (_currentPage + 1) % widget.services.length;
      _controller.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _goToPage(int index) {
    _controller.animateToPage(
      index,
      duration: _disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    if (services.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        SizedBox(
          height: 320,
          child: Semantics(
            container: true,
            label: 'Carousel layanan yang tersedia',
            child: PageView.builder(
              controller: _controller,
              itemCount: services.length,
              onPageChanged: (index) {
                setState(() => _currentPage = index);
              },
              itemBuilder: (context, index) {
                final service = services[index];
                final isActive = index == _currentPage;
                return AnimatedContainer(
                  duration: _disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  margin: EdgeInsets.fromLTRB(
                    5,
                    isActive ? 2 : 8,
                    11,
                    isActive ? 8 : 14,
                  ),
                  child: _ServiceCard(
                    service: service,
                    isActive: isActive,
                    onBook: widget.onBook,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.space8),
        Semantics(
          liveRegion: true,
          label:
              'Layanan ${_currentPage + 1} dari ${services.length}: '
              '${services[_currentPage].name}',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(services.length, (index) {
              final isActive = index == _currentPage;
              return Semantics(
                button: true,
                selected: isActive,
                label:
                    'Layanan ${services[index].name}, '
                    '${index + 1} dari ${services.length}',
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _goToPage(index),
                    child: Center(
                      child: AnimatedContainer(
                        duration: _disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        width: isActive ? 24 : 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.deepNavy
                              : AppColors.dustyBlue,
                          borderRadius: BorderRadius.circular(AppRadii.badge),
                          border: isActive
                              ? Border.all(color: AppColors.oceanBlue)
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.isActive,
    required this.onBook,
  });

  final ServiceItem service;
  final bool isActive;
  final VoidCallback onBook;

  ({IconData icon, Color color, String label}) _visualForService() {
    final name = service.name.toLowerCase();
    if (name.contains('color') || name.contains('warna')) {
      return (
        icon: Icons.palette_outlined,
        color: AppColors.oceanBlue,
        label: 'WARNA & EKSPRESI',
      );
    }
    if (name.contains('treatment') || name.contains('perawatan')) {
      return (
        icon: Icons.spa_outlined,
        color: AppColors.success,
        label: 'PERAWATAN RAMBUT',
      );
    }
    if (name.contains('style') || name.contains('styling')) {
      return (
        icon: Icons.auto_awesome_outlined,
        color: AppColors.warning,
        label: 'TATA RAMBUT',
      );
    }
    if (name.contains('wash') ||
        name.contains('cuci') ||
        name.contains('keramas')) {
      return (
        icon: Icons.water_drop_outlined,
        color: AppColors.information,
        label: 'CUCI & SEGARKAN',
      );
    }
    if (name.contains('shave') || name.contains('jenggot')) {
      return (
        icon: Icons.face_retouching_natural_outlined,
        color: AppColors.deepNavy,
        label: 'GROOMING',
      );
    }
    return (
      icon: Icons.content_cut_rounded,
      color: AppColors.oceanBlue,
      label: 'POTONGAN RAMBUT',
    );
  }

  @override
  Widget build(BuildContext context) {
    final visual = _visualForService();
    return Card(
      clipBehavior: Clip.antiAlias,
      color: AppColors.surface,
      elevation: isActive ? AppElevation.raised : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(
          color: isActive ? AppColors.oceanBlue : AppColors.border,
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 112,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    visual.color.withValues(alpha: 0.17),
                    AppColors.warmIvory,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadii.button),
              ),
              child: Row(
                children: [
                  const SizedBox(width: AppSpacing.space20),
                  Icon(visual.icon, size: 38, color: visual.color),
                  const SizedBox(width: AppSpacing.space12),
                  Expanded(
                    child: Text(
                      visual.label,
                      maxLines: 2,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.space12),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.space12),
            Text(
              service.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.deepNavy,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.space4),
            Expanded(
              child: Text(
                service.description?.trim().isNotEmpty == true
                    ? service.description!
                    : 'Deskripsi layanan belum tersedia.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatCustomerCurrency(service.price),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.deepNavy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.schedule_outlined,
                  size: 16,
                  color: AppColors.oceanBlue,
                ),
                const SizedBox(width: AppSpacing.space4),
                Text(
                  '${service.durationMinutes} mnt',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.space8),
            SizedBox(
              height: 42,
              child: OutlinedButton(
                onPressed: onBook,
                child: const Text('Pilih saat reservasi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
