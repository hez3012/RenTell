import 'package:intl/intl.dart';

/// Formatting helpers. Mock data is already in Philippine local time; the real
/// Supabase layer will convert UTC → Asia/Manila before display.
class AppFormat {
  AppFormat._();

  static final NumberFormat _peso = NumberFormat.currency(
    locale: 'en_US',
    symbol: '₱',
    decimalDigits: 2,
  );
  static final DateFormat _date = DateFormat('MMM d, y');
  static final DateFormat _dateTime = DateFormat('MMM d, y • h:mm a');
  static final DateFormat _time = DateFormat('h:mm a');

  static String peso(int centavos) => _peso.format(centavos / 100);

  static String date(DateTime value) => _date.format(value);

  static String dateTime(DateTime value) => _dateTime.format(value);

  static String time(DateTime value) => _time.format(value);

  static String timePht(DateTime value) => '${_time.format(value)} PHT';

  static String relative(DateTime value, {DateTime? now}) {
    final DateTime reference = now ?? DateTime(2026, 12, 28, 10, 0);
    final Duration diff = reference.difference(value);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return date(value);
  }

  /// Parses a peso input like "3,000" or "3000.50" into integer centavos.
  /// Returns null if invalid or zero.
  static int? parsePesoToCentavos(String input) {
    final String cleaned = input.replaceAll(RegExp(r'[₱,\s]'), '');
    if (cleaned.isEmpty) return null;
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(cleaned)) return null;
    final List<String> parts = cleaned.split('.');
    final int? pesos = int.tryParse(parts[0]);
    if (pesos == null) return null;
    final String centsText = parts.length > 1
        ? parts[1].padRight(2, '0')
        : '00';
    final int cents = int.tryParse(centsText) ?? 0;
    final int total = pesos * 100 + cents;
    return total > 0 ? total : null;
  }

  /// Formats an 8-character normalized invitation code as XXXX-XXXX.
  static String formatInvitationCode(String code) {
    final String normalized = code.toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]'),
      '',
    );
    if (normalized.length == 8) {
      return '${normalized.substring(0, 4)}-${normalized.substring(4)}';
    }
    return normalized;
  }

  /// 1 -> 1st, 2 -> 2nd, 11 -> 11th, 22 -> 22nd.
  static String ordinal(int number) {
    final int mod100 = number % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${number}th';
    switch (number % 10) {
      case 1:
        return '${number}st';
      case 2:
        return '${number}nd';
      case 3:
        return '${number}rd';
      default:
        return '${number}th';
    }
  }
}
