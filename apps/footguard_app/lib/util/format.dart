import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

double? asD(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int? asI(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
Map<String, dynamic> asM(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<Map<String, dynamic>> asL(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : <Map<String, dynamic>>[];

String fmtNum(dynamic v, {int digits = 1, String empty = '—'}) {
  final d = asD(v);
  if (d == null) return empty;
  return d.toStringAsFixed(digits);
}

String fmtSigned(dynamic v, {int digits = 1}) {
  final d = asD(v);
  if (d == null) return '—';
  final txt = d.abs().toStringAsFixed(digits);
  // Values that round to zero get no sign (avoids "−0.0").
  if (double.parse(txt) == 0) return txt;
  return '${d > 0 ? '+' : '−'}$txt';
}

String fmtInt(dynamic v) {
  final d = asD(v);
  if (d == null) return '—';
  return NumberFormat.decimalPattern('en_IN').format(d.round());
}

DateTime? parseTs(dynamic s) => s is String ? DateTime.tryParse(s) : null;

String hhmm(DateTime? t) => t == null ? '—' : DateFormat('HH:mm').format(t);
String dayMonth(DateTime? t) => t == null ? '—' : DateFormat('d MMM').format(t);
String dayMonthTime(DateTime? t) => t == null ? '—' : DateFormat('d MMM, HH:mm').format(t);
String isoDate(DateTime t) => DateFormat('yyyy-MM-dd').format(t);

String fmtMinutes(dynamic minutes, String h, String m) {
  final v = asI(minutes) ?? 0;
  if (v < 60) return '$v $m';
  return '${v ~/ 60} $h ${v % 60} $m';
}

/// Open the phone dialer. On web this hands `tel:` to the OS.
Future<void> callNumber(String? phone) async {
  if (phone == null || phone.isEmpty) return;
  final uri = Uri(scheme: 'tel', path: phone);
  try {
    await launchUrl(uri);
  } catch (_) {/* no dialer (desktop web): nothing to do */}
}
