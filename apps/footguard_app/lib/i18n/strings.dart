import 'dart:convert';

import 'package:flutter/services.dart';

/// Tiny string table loaded from assets/i18n/{en,hi,mr}.json (copies of shared/i18n).
/// Keys are dotted paths: `t('home.today')`. Missing Hindi / Marathi keys fall back to English, then to the key.
class Strings {
  Strings._(this._tables);

  final Map<String, Map<String, dynamic>> _tables;

  static Future<Strings> load() async {
    final tables = <String, Map<String, dynamic>>{};
    for (final l in const ['en', 'hi', 'mr']) {
      final raw = await rootBundle.loadString('assets/i18n/$l.json');
      tables[l] = json.decode(raw) as Map<String, dynamic>;
    }
    return Strings._(tables);
  }

  /// For tests.
  factory Strings.fromMaps(Map<String, Map<String, dynamic>> m) => Strings._(m);

  String get(String lang, String key) {
    return _lookup(_tables[lang], key) ?? _lookup(_tables['en'], key) ?? key;
  }

  String? _lookup(Map<String, dynamic>? table, String key) {
    if (table == null) return null;
    dynamic cur = table;
    for (final part in key.split('.')) {
      if (cur is Map<String, dynamic> && cur.containsKey(part)) {
        cur = cur[part];
      } else {
        return null;
      }
    }
    return cur is String ? cur : null;
  }

  bool has(String key) => _lookup(_tables['en'], key) != null;
}
