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
}
