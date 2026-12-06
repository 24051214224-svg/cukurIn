import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/formatters/customer_formatters.dart';
import '../../models/loyalty_transaction.dart';
import '../../services/auth_exception.dart';
import '../../services/customer_api_client.dart';

class LoyaltyHistoryScreen extends StatefulWidget {
  const LoyaltyHistoryScreen({
    super.key,
    required this.apiClient,
    required this.balance,
  });

  final CustomerApiClient apiClient;
  final int balance;

  @override
  State<LoyaltyHistoryScreen> createState() => _LoyaltyHistoryScreenState();
}

class _LoyaltyHistoryScreenState extends State<LoyaltyHistoryScreen> {
  late Future<List<LoyaltyTransaction>> _history;

  @override
  void initState() {
    super.initState();
    _history = widget.apiClient.getLoyaltyHistory();
  }

  void _retry() {
    setState(() {
      _history = widget.apiClient.getLoyaltyHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Riwayat poin'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.deepNavy,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.deepNavy,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SALDO SAAT INI',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.dustyBlue,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${widget.balance} poin',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: AppColors.cloudWhite,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<LoyaltyTransaction>>(
              future: _history,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.oceanBlue,
                    ),
                  );
                }
                if (snapshot.hasError) {
                  final error = snapshot.error;
                  return _MessageState(
                    message: error is AuthException
                        ? error.message
                        : 'Riwayat poin tidak dapat dimuat.',
                    onRetry: _retry,
                  );
                }

                final history = snapshot.data!;
                if (history.isEmpty) {
                  return const _MessageState(
                    message: 'Belum ada transaksi poin.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: history.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final transaction = history[index];
                    final earned = transaction.type == 'earn';
                    return Card(
                      color: AppColors.surface,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: earned
                              ? AppColors.successSurface
                              : AppColors.warningSurface,
                          foregroundColor: earned
                              ? AppColors.success
                              : AppColors.warning,
                          child: Icon(
                            earned ? Icons.add_rounded : Icons.remove_rounded,
                          ),
                        ),
                        title: Text(
                          transaction.description?.trim().isNotEmpty == true
                              ? transaction.description!
                              : earned
                              ? 'Poin diperoleh'
                              : 'Poin digunakan',
                        ),
                        subtitle: Text(
                          formatCustomerDateTime(transaction.createdAt),
                        ),
                        trailing: Text(
                          '${transaction.points > 0 ? '+' : ''}'
                          '${transaction.points} poin',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: earned
                                    ? AppColors.success
                                    : AppColors.warning,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
