import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footguard_lite/data.dart';
import 'package:footguard_lite/main.dart';
import 'package:footguard_lite/screens/report.dart';
import 'package:footguard_lite/strings.dart';

Future<void> font(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

void main() {
  final dir = Directory.systemTemp.createTempSync('footguard');

  setUpAll(() async {
    await font('Geist', 'assets/fonts/Geist.ttf');
    await font('MaterialIcons', 'D:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('footguard'),
      (call) async => call.method == 'filesDir' ? dir.path : null,
    );
  });

  // 360 x 740 dp: a small Android phone, so overflows show up.
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  }

  for (var lang = 0; lang < languageNames.length; lang++) {
    testWidgets('every screen fits, language $lang', (tester) async {
      phone(tester);
      await tester.runAsync(() async {
        await store.load();
        await store.reset();
      });
      language = lang;
      await tester.pumpWidget(const FootGuardApp());
      await tester.pumpAndSettle();
      if (lang == 0) await shot(tester, 'home');

      await tester.tap(find.text(t('feet')).last);
      await tester.pumpAndSettle();
      if (lang == 0) await shot(tester, 'feet');
      await tester.tap(find.text('${t('press')} kPa'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(t('reports')).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('home')).last);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.medical_services_outlined));
      await tester.pumpAndSettle();
      if (lang == 0) await shot(tester, 'doctor');

      await tester.tap(find.text('Sunita Jadhav'));
      await tester.pumpAndSettle();
      expect(find.byType(ReportPage), findsOneWidget);
      if (lang == 0) await shot(tester, 'report');
      await tester.scrollUntilVisible(find.text(t('details')), 200);
      await tester.tap(find.text(t('details')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(t('come')), 200);
      await tester.runAsync(() async {
        await tester.tap(find.text(t('come')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(store.reports.firstWhere((r) => r.id == 's1').reply, 'come');
    });
  }
}
