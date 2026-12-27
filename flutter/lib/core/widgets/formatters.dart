import 'package:intl/intl.dart';

class Formatters {
  static final NumberFormat _currency = NumberFormat('#,##0.00');
  static final DateFormat _date = DateFormat('yyyy-MM-dd');
  static final DateFormat _dateTime = DateFormat('yyyy-MM-dd HH:mm');

  static String money(dynamic value) {
    final numVal = value is num ? value : num.tryParse(value?.toString() ?? '0') ?? 0;
    return '${_currency.format(numVal)} ETB';
  }

  static String date(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final parsed = DateTime.tryParse(iso);
    return parsed == null ? iso : _date.format(parsed.toLocal());
  }

  static String dateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final parsed = DateTime.tryParse(iso);
    return parsed == null ? iso : _dateTime.format(parsed.toLocal());
  }
}
