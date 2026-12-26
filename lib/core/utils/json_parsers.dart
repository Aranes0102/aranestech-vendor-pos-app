import 'package:intl/intl.dart';

double parseDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  if (value is String) {
    final cleaned = value.trim().replaceAll(',', '');
    if (cleaned.isEmpty) return fallback;
    return double.tryParse(cleaned) ?? fallback;
  }
  return fallback;
}

int parseInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) {
    final cleaned = value.trim().replaceAll(',', '');
    if (cleaned.isEmpty) return fallback;
    return int.tryParse(cleaned) ?? double.tryParse(cleaned)?.round() ?? fallback;
  }
  return fallback;
}

bool parseBool(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final s = value.trim().toLowerCase();
    if (s == '1' || s == 'true' || s == 'yes') return true;
    if (s == '0' || s == 'false' || s == 'no' || s == '') return false;
  }
  return fallback;
}

DateTime? parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  final raw = value.toString().trim();
  if (raw.isEmpty) return null;
  // MySQL DATETIME strings like "2026-12-27 03:15:00" represent UTC in pisowifi-store
  final sqlPattern = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$');
  if (sqlPattern.hasMatch(raw)) {
    return DateTime.tryParse('${raw.replaceFirst(' ', 'T')}Z');
  }
  return DateTime.tryParse(raw);
}

final NumberFormat _pesoFormat = NumberFormat('#,##0.00', 'en_US');

String formatPeso(num amount, {bool ascii = false}) {
  final prefix = ascii ? 'P' : '₱';
  if (amount < 0) {
    return '-$prefix${_pesoFormat.format(amount.abs())}';
  }
  return '$prefix${_pesoFormat.format(amount)}';
}

String formatDateTimePh(DateTime? dt) {
  if (dt == null) return '-';
  final ph = dt.toUtc().add(const Duration(hours: 8));
  return DateFormat('MMM d, yyyy  h:mm a').format(ph);
}

String formatTimePh(DateTime? dt) {
  if (dt == null) return '-';
  final ph = dt.toUtc().add(const Duration(hours: 8));
  return DateFormat('h:mm a').format(ph);
}
