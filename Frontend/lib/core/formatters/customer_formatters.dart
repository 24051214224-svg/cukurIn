String formatCustomerDateTime(DateTime value) {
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
  final local = value.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year} · $hour:$minute';
}

String formatCustomerCurrency(double value) {
  final digits = value.toStringAsFixed(0);
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'Rp $grouped';
}

String customerInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) {
    return '?';
  }
  if (words.length == 1) {
    return words.first.substring(0, 1).toUpperCase();
  }
  return '${words.first.substring(0, 1)}${words[1].substring(0, 1)}'
      .toUpperCase();
}

String customerStatusLabel(String status) {
  switch (status) {
    case 'pending':
      return 'Menunggu konfirmasi';
    case 'confirmed':
      return 'Dikonfirmasi';
    case 'in_progress':
      return 'Sedang berlangsung';
    case 'awaiting_payment':
      return 'Menunggu pembayaran';
    case 'completed':
      return 'Selesai';
    case 'cancelled':
      return 'Dibatalkan';
    case 'no_show':
      return 'Tidak hadir';
    case 'waiting':
      return 'Menunggu antrean';
    case 'called':
      return 'Dipanggil';
    case 'serving':
      return 'Sedang dilayani';
    default:
      return status;
  }
}
