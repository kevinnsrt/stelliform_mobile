/// Utility helpers for Indonesian date and time formatting without locale race conditions.
abstract final class DateFormatter {
  static const List<String> _shortMonths = [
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

  static const List<String> _fullMonths = [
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

  static const List<String> _weekdays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  /// Formats [date] in local time as `26 Nov 2026`.
  static String formatShortDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = _shortMonths[local.month - 1];
    return '$day $month ${local.year}';
  }

  /// Formats [date] in local time as `26 Nov 2026, 14:30`.
  static String formatDateTime(DateTime date) {
    final local = date.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${formatShortDate(local)}, $hour:$minute';
  }

  /// Formats [date] in local time as `Kamis, 26 November 2026`.
  static String formatFullDate(DateTime date) {
    final local = date.toLocal();
    final weekday = _weekdays[local.weekday - 1];
    final month = _fullMonths[local.month - 1];
    return '$weekday, ${local.day} $month ${local.year}';
  }

  /// Formats only the local time portion of [date] as `14:30`.
  static String formatTime(DateTime date) {
    final local = date.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
