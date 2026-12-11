import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footguard_app/app.dart';
import 'package:footguard_app/i18n/strings.dart';
import 'package:footguard_app/state/app_state.dart';
import 'package:footguard_app/widgets/chips.dart';
import 'package:footguard_app/widgets/foot_heat_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

Strings _strings() {
  Map<String, dynamic> read(String l) =>
      json.decode(File('assets/i18n/$l.json').readAsStringSync()) as Map<String, dynamic>;
  return Strings.fromMaps({'en': read('en'), 'hi': read('hi'), 'mr': read('mr')});
}

void main() {
  for (final lang in ['hi', 'mr']) {
    test('i18n: every English key exists in $lang', () {
      final en = json.decode(File('assets/i18n/en.json').readAsStringSync()) as Map<String, dynamic>;
      final tr = json.decode(File('assets/i18n/$lang.json').readAsStringSync()) as Map<String, dynamic>;
      final missing = <String>[];
      void walk(Map<String, dynamic> a, Map<String, dynamic>? b, String prefix) {
        a.forEach((k, v) {
          if (k.startsWith('_')) return;
          if (v is Map<String, dynamic>) {
            walk(v, b?[k] as Map<String, dynamic>?, '$prefix$k.');
          } else if (b == null || b[k] == null) {
            missing.add('$prefix$k');
          }
        });
      }

      walk(en, tr, '');
      expect(missing, isEmpty);
    });
  }

  test('strings fall back to English, then to the key', () {
    final s = _strings();
    expect(s.get('hi', 'common.yes'), 'हाँ');
    expect(s.get('en', 'status.no_change'), 'No unusual change found');
    expect(s.get('hi', 'does.not.exist'), 'does.not.exist');
    expect(s.get('mr', 'common.yes'), 'होय');
  });

  test('live frame -> ΔT per site (L − R) and hottest site', () {
    final d = FootData.fromLive({
      'shoes': {
        'L': {
          'pressure_kpa': {'hallux': 30, 'met1': 50, 'met3': 40, 'met5': 20, 'midfoot': 15, 'heel': 45},
          'temp_c': {'hallux': 30.5, 'met1': 34.7, 'heel': 31.4},
        },
        'R': {
          'pressure_kpa': {'hallux': 31, 'met1': 51, 'met3': 37, 'met5': 31, 'midfoot': 18, 'heel': 50},
          'temp_c': {'hallux': 30.2, 'met1': 31.3, 'heel': 31.3},
        },
      },
    });
    expect(d.deltaT['met1'], closeTo(3.4, 0.01));
    expect(d.hotFoot, 'L');
    expect(d.hotSite, 'met1');
  });

  testWidgets('app boots to the welcome screen with the demo ribbon', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final app = AppState(prefs, _strings());
    await tester.pumpWidget(FootGuardApp(state: app));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('CONCEPT DEMO – SIMULATED DATA'), findsOneWidget);
    expect(find.text('CATCH IT BEFORE IT OPENS.'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);

    // The language picker is the only language control; choosing Marathi makes the ribbon follow.
    expect(find.byType(LangPicker), findsOneWidget);
    await app.setLang('mr', syncServer: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(app.lang, 'mr');
    expect(find.text('कॉन्सेप्ट डेमो – सिम्युलेटेड डेटा'), findsOneWidget);

    // Let pending network futures settle (no backend in tests) without leaving timers.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
