import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/formatters/customer_formatters.dart';
import '../../models/booking_details.dart';
import '../../services/auth_exception.dart';
import '../../services/customer_api_client.dart';
import '../../widgets/app_status_badge.dart';

class CustomerBookingDetailsSheet extends StatefulWidget {
  const CustomerBookingDetailsSheet({
    super.key,
    required this.apiClient,
    required this.bookingId,
  });

  final CustomerApiClient apiClient;
  final String bookingId;

  @override
  State<CustomerBookingDetailsSheet> createState() =>
      _CustomerBookingDetailsSheetState();
}

class _CustomerBookingDetailsSheetState
    extends State<CustomerBookingDetailsSheet> {
  late Future<BookingDetails> _details;

  @override
  void initState() {
    super.initState();
    _details = widget.apiClient.getBookingDetails(widget.bookingId);
  }

  void _retry() {
    setState(() {
      _details = widget.apiClient.getBookingDetails(widget.bookingId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.88,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: FutureBuilder<BookingDetails>(
            future: _details,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.oceanBlue),
                );
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                return _DetailsMessage(
                  message: error is AuthException
                      ? error.message
                      : 'Detail reservasi tidak dapat dimuat.',
                  onRetry: _retry,
                );
              }

              return _BookingDetailsContent(details: snapshot.data!);
            },
          ),
        ),
      ),
    );
  }
}

class _BookingDetailsContent extends StatelessWidget {
  const _BookingDetailsContent({required this.details});

  final BookingDetails details;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Detail reservasi',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.deepNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            AppStatusBadge.forStatus(
              status: details.status,
              label: customerStatusLabel(details.status),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          details.bookingCode,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: ListView(
            children: [
              _DetailLine(
                icon: Icons.person_outline_rounded,
                label: 'Pelanggan',
                value: details.customerName,
              ),
              _DetailLine(
                icon: Icons.content_cut_rounded,
                label: 'Barber',
                value: details.barberName,
              ),
              _DetailLine(
                icon: Icons.calendar_month_outlined,
                label: 'Tanggal dan jam',
                value: formatCustomerDateTime(details.startAt),
              ),
              _DetailLine(
                icon: Icons.event_available_outlined,
                label: 'Sumber reservasi',
                value: details.source == 'walk_in' ? 'Walk-in' : 'Online',
              ),
              const SizedBox(height: 12),
              Text(
                'Layanan',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.deepNavy,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              for (final item in details.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.content_cut_rounded,
                        size: 18,
                        color: AppColors.oceanBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${item.serviceName} · ${item.durationMinutes} menit',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        formatCustomerCurrency(item.subtotal),
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    formatCustomerCurrency(details.totalPrice),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.deepNavy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (details.notes?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 16),
                Text(
                  'Catatan',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.deepNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(details.notes!),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.oceanBlue),
          const SizedBox(width: 8),
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.deepNavy,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsMessage extends StatelessWidget {
  const _DetailsMessage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}
