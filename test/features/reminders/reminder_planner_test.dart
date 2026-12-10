import 'package:flutter_test/flutter_test.dart';
import 'package:karyad/features/garage/application/garage_controller.dart';
import 'package:karyad/features/garage/data/garage_repository.dart';
import 'package:karyad/features/garage/domain/vehicle.dart';
import 'package:karyad/features/reminders/application/reminder_planner.dart';

import '../../helpers/catalog_fixture.dart';

class _RecordingScheduler implements ReminderScheduler {
  final calls = <List<ScheduledReminder>>[];

  @override
  Future<void> replaceAll(List<ScheduledReminder> reminders) async =>
      calls.add(reminders);
}

void main() {
  late DateTime now;
  late GarageController garage;
  const planner = ReminderPlanner();

  setUp(() async {
    now = DateTime(2026, 11, 27, 12);
    garage = GarageController(
      repository: InMemoryGarageRepository(),
      catalog: loadCatalog(),
      clock: () => now,
    );
    await garage.load();
  });

  List<String> keys() => planner.plan(garage).map((r) => r.key).toList();

  test('no cars, no reminders', () {
    expect(planner.plan(garage), isEmpty);
  });

  test(
    'a service date gives a week-before and an on-the-day reminder',
    () async {
      final car = await garage.addVehicle(
        modelId: 'quick',
        usage: VehicleUsage.personal,
        currentKm: 30000,
      );
      final reminders = planner.plan(garage);
      final service = reminders
          .where((r) => r.key.contains(':service:'))
          .toList();
      expect(service.map((r) => r.key), [
        '${car.id}:service:7',
        '${car.id}:service:0',
      ]);
      final due = garage.planFor(garage.activeVehicle!)!.nextVisit!.dueDate!;
      expect(service.last.when, DateTime(due.year, due.month, due.day, 10));
      expect(
        service.first.when,
        DateTime(due.year, due.month, due.day - 7, 10),
      );
      expect(service.last.title, contains('کوییک'));
    },
  );

  test('documents remind a month, a week and the day before', () async {
    final car = await garage.addVehicle(
      modelId: 'quick',
      usage: VehicleUsage.personal,
      currentKm: 30000,
    );
    await garage.setDocumentExpiry(
      car.id,
      VehicleDocument.insurance,
      DateTime(2027, 3, 1),
    );
    expect(keys().where((k) => k.contains('insurance')), [
      '${car.id}:insurance:30',
      '${car.id}:insurance:7',
      '${car.id}:insurance:0',
    ]);
  });

  test('reminders in the past are dropped', () async {
    final car = await garage.addVehicle(
      modelId: 'quick',
      usage: VehicleUsage.personal,
      currentKm: 30000,
    );
    // Expires in 10 days: the 30-day reminder is already past.
    await garage.setDocumentExpiry(
      car.id,
      VehicleDocument.inspection,
      DateTime(2026, 12, 7),
    );
    expect(keys().where((k) => k.contains('inspection')), [
      '${car.id}:inspection:7',
      '${car.id}:inspection:0',
    ]);
    expect(planner.plan(garage).every((r) => r.when.isAfter(now)), isTrue);
  });

  test('with the daily check-in off, a prompt comes when the reading '
      'gets old', () async {
    await garage.setDailyCheckIn(false);
    final personal = await garage.addVehicle(
      modelId: 'quick',
      usage: VehicleUsage.personal,
      currentKm: 30000,
    );
    final work = await garage.addVehicle(
      modelId: 'dena-plus',
      usage: VehicleUsage.work,
      currentKm: 90000,
    );
    final byKey = {for (final r in planner.plan(garage)) r.key: r.when};
    expect(byKey['${personal.id}:reading'], DateTime(2026, 12, 11, 19));
    expect(byKey['${work.id}:reading'], DateTime(2026, 12, 4, 19));

    // Long stale: prompt tomorrow evening instead of in the past.
    now = DateTime(2027, 2, 1, 12);
    final later = {for (final r in planner.plan(garage)) r.key: r.when};
    expect(later['${personal.id}:reading'], DateTime(2027, 2, 2, 19));
  });

  test('asks every evening, once for all cars', () async {
    await garage.addVehicle(
      modelId: 'quick',
      usage: VehicleUsage.personal,
      currentKm: 30000,
    );
    await garage.addVehicle(
      modelId: 'dena-plus',
      usage: VehicleUsage.work,
      currentKm: 90000,
    );
    // Both cars were just added, so tonight is already answered.
    final daily = planner
        .plan(garage)
        .where((r) => r.key.startsWith('daily:'))
        .toList();
    expect(daily, hasLength(10));
    expect(daily.first.key, 'daily:2026-11-28');
    expect(daily.first.when, DateTime(2026, 11, 28, 21));
    expect(daily.first.title, 'امروز چقدر رانندگی کردی؟');
    expect(ReminderPlanner.asksForReading(daily.first.key), isTrue);
    expect(keys().where((k) => k.endsWith(':reading')), isEmpty);

    // The next day, nothing entered yet: tonight is asked too, at the
    // hour the user picked.
    now = DateTime(2026, 11, 28, 9);
    await garage.setDailyCheckInHour(20);
    final next = planner.plan(garage).where((r) => r.key.startsWith('daily:'));
    expect(next.first.when, DateTime(2026, 11, 28, 20));
  });

  test('warns before the km limit at the measured pace', () async {
    final car = await garage.addVehicle(
      modelId: 'quick',
      usage: VehicleUsage.personal,
      currentKm: 30000,
    );
    // 100 km a day for a week.
    now = DateTime(2026, 12, 4, 13);
    await garage.addReading(car.id, 30700);
    final visit = garage.planFor(garage.activeVehicle!)!.nextVisit!;
    final days = ((visit.dueKm! - 30700) / 100).ceil();
    final reach = DateTime(2026, 12, 4 + (days < 0 ? 0 : days), 10);
    final byKey = {for (final r in planner.plan(garage)) r.key: r.when};
    if (visit.dueDate == null || reach.isBefore(visit.dueDate!)) {
      expect(byKey['${car.id}:pace:0'], reach);
    } else {
      expect(byKey.keys.where((k) => k.contains(':pace:')), isEmpty);
    }

    // With no pace yet (a single day of readings) there is no guess.
    final fresh = await garage.addVehicle(
      modelId: 'dena-plus',
      usage: VehicleUsage.personal,
      currentKm: 50000,
    );
    expect(
      planner.plan(garage).where((r) => r.key.startsWith('${fresh.id}:pace')),
      isEmpty,
    );
  });

  test(
    'today\'s distance becomes a reading from yesterday\'s number',
    () async {
      final car = await garage.addVehicle(
        modelId: 'quick',
        usage: VehicleUsage.personal,
        currentKm: 30000,
      );
      now = DateTime(2026, 11, 28, 21);
      expect(await garage.addTodayDistance(car.id, 40), isTrue);
      expect(garage.activeVehicle!.lastReading.km, 30040);
      // Corrected later the same evening: still counted from yesterday.
      expect(await garage.addTodayDistance(car.id, 55), isTrue);
      expect(garage.activeVehicle!.lastReading.km, 30055);
      expect(await garage.addTodayDistance(car.id, 10), isFalse);
    },
  );

  test('sorted by time and capped', () async {
    for (var i = 0; i < 12; i++) {
      final car = await garage.addVehicle(
        modelId: 'quick',
        usage: VehicleUsage.personal,
        currentKm: 30000 + i,
      );
      for (final d in VehicleDocument.values) {
        await garage.setDocumentExpiry(car.id, d, DateTime(2027, 6, 1 + i));
      }
    }
    final reminders = const ReminderPlanner(max: 20).plan(garage);
    expect(reminders, hasLength(20));
    for (var i = 1; i < reminders.length; i++) {
      expect(reminders[i].when.isBefore(reminders[i - 1].when), isFalse);
    }
  });

  test('sync reschedules on every change and clears when turned off', () async {
    final scheduler = _RecordingScheduler();
    final sync = ReminderSync(garage: garage, scheduler: scheduler)..start();
    await sync.settled();
    expect(scheduler.calls.last, isEmpty);

    await garage.addVehicle(
      modelId: 'quick',
      usage: VehicleUsage.personal,
      currentKm: 30000,
    );
    await sync.settled();
    expect(scheduler.calls.last, isNotEmpty);

    await garage.setRemindersEnabled(false);
    await sync.settled();
    expect(scheduler.calls.last, isEmpty);
    sync.dispose();
  });
}
