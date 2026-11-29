import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:karyad/app/app.dart';
import 'package:karyad/features/catalog/data/catalog_repository.dart';
import 'package:karyad/features/garage/application/garage_controller.dart';
import 'package:karyad/features/garage/data/garage_repository.dart';
import 'package:karyad/features/garage/domain/vehicle.dart';
import 'package:material_ui/material_ui.dart';

/// Measures frame times while scrolling the longest screens, on a real
/// (emulated) Android device in profile mode. Run by .github/workflows/perf.yml.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<GarageController> app(WidgetTester tester, {bool seeded = false}) async {
    final catalog = await CatalogRepository().load();
    final controller = GarageController(
      repository: InMemoryGarageRepository(),
      catalog: catalog,
    );
    await controller.load();
    if (seeded) {
      for (final (model, km) in [('dena-plus', 62400), ('quick', 31000)]) {
        final car = await controller.addVehicle(
          modelId: model,
          usage: VehicleUsage.personal,
          currentKm: km,
          nextOilChangeKm: km + 6000,
        );
        for (var i = 0; i < 12; i++) {
          await controller.recordVisit(
            vehicleId: car.id,
            km: km - 60000 + i * 5000,
            partIds: const ['engine_oil', 'air_filter'],
            date: DateTime.now().subtract(Duration(days: 400 - i * 30)),
            costRial: 15000000,
          );
        }
        await controller.setDocumentExpiry(
          car.id,
          VehicleDocument.insurance,
          DateTime.now().add(const Duration(days: 20)),
        );
      }
    }
    await tester.pumpWidget(KaryadApp(controller: controller));
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> flingUpAndDown(WidgetTester tester) async {
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 3; i++) {
      await tester.fling(list, const Offset(0, -500), 2500);
      await tester.pumpAndSettle();
      await tester.fling(list, const Offset(0, 500), 2500);
      await tester.pumpAndSettle();
    }
  }

  // Calibration: a plain list, to separate the emulator's own cost from ours.
  testWidgets('control', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            itemCount: 200,
            itemBuilder: (_, i) => ListTile(
              title: Text('ردیف شماره $i'),
              subtitle: const Text('یک متن کوتاه برای آزمایش'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await binding.watchPerformance(
      () => flingUpAndDown(tester),
      reportKey: 'control',
    );
  });

  testWidgets('model list', (tester) async {
    await app(tester);
    await tester.tap(find.text('شروع کنیم'));
    await tester.pumpAndSettle();
    await binding.watchPerformance(
      () => flingUpAndDown(tester),
      reportKey: 'model_list',
    );
  });

  testWidgets('home', (tester) async {
    await app(tester, seeded: true);
    await binding.watchPerformance(
      () => flingUpAndDown(tester),
      reportKey: 'home',
    );
  });

  testWidgets('history', (tester) async {
    await app(tester, seeded: true);
    await tester.tap(find.text('سوابق'));
    await tester.pumpAndSettle();
    final list = find.byType(Scrollable).last;
    await binding.watchPerformance(() async {
      for (var i = 0; i < 3; i++) {
        await tester.fling(list, const Offset(0, -600), 2500);
        await tester.pumpAndSettle();
        await tester.fling(list, const Offset(0, 600), 2500);
        await tester.pumpAndSettle();
      }
    }, reportKey: 'history');
  });
}
