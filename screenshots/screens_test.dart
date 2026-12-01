// Renders the main screens to PNG files for design review.
//
// Not part of `flutter test` (which only runs test/). Run with:
//   flutter test screenshots --update-goldens
// The images land in screenshots/out/.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karyad/app/app.dart';
import 'package:karyad/features/garage/application/garage_controller.dart';
import 'package:karyad/features/garage/data/garage_repository.dart';
import 'package:karyad/features/garage/domain/vehicle.dart';
import 'package:material_ui/material_ui.dart';

import '../test/helpers/catalog_fixture.dart';

Future<void> _loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final path in files) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Future<void> _loadFonts() async {
  await _loadFont('Vazirmatn', [
    for (final w in ['Regular', 'Medium', 'Bold', 'ExtraBold'])
      'assets/fonts/Vazirmatn-$w.ttf',
  ]);
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    await _loadFont('MaterialIcons', [
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  }
}

Future<GarageController> _pump(WidgetTester tester, {bool seeded = true}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  addTearDown(tester.view.reset);
  final controller = GarageController(
    repository: InMemoryGarageRepository(),
    catalog: loadCatalog(),
    clock: () => DateTime(2026, 11, 27),
  );
  await controller.load();
  if (seeded) {
    final car = await controller.addVehicle(
      modelId: 'dena-plus',
      usage: VehicleUsage.personal,
      currentKm: 64200,
      nextOilChangeKm: 68000,
      color: CarColor.white,
      lastReplacedKm: const {'air_filter': 55000, 'spark_plugs': 40000},
    );
    await controller.recordVisit(
      vehicleId: car.id,
      km: 58000,
      partIds: const ['engine_oil', 'air_filter'],
      date: DateTime(2026, 7, 2),
      costRial: 32000000,
    );
    await controller.recordVisit(
      vehicleId: car.id,
      km: 61000,
      partIds: const ['front_brake_pads'],
      date: DateTime(2026, 9, 20),
      costRial: 18000000,
    );
    await controller.addReading(car.id, 64200);
    await controller.setDocumentExpiry(
      car.id,
      VehicleDocument.insurance,
      DateTime(2026, 12, 15),
    );
  }
  await tester.pumpWidget(KaryadApp(controller: controller));
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _shot(String name) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));

void main() {
  setUpAll(_loadFonts);

  testWidgets('welcome', (tester) async {
    await _pump(tester, seeded: false);
    await _shot('01-welcome');
    await tester.tap(find.text('شروع کنیم'));
    await tester.pumpAndSettle();
    await _shot('02-model-picker');
  });

  testWidgets('home, history, settings', (tester) async {
    await _pump(tester);
    await _shot('03-home');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await _shot('04-home-scrolled');
    await tester.tap(find.text('سوابق'));
    await tester.pumpAndSettle();
    await _shot('05-history');
    await tester.tap(find.text('تنظیمات'));
    await tester.pumpAndSettle();
    await _shot('06-settings');
  });
}
