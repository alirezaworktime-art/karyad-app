import '../../../core/format/persian_format.dart';
import '../../garage/application/garage_controller.dart';
import '../../garage/domain/vehicle.dart';

/// One notification to show at [when].
class ScheduledReminder {
  const ScheduledReminder({
    required this.key,
    required this.when,
    required this.title,
    required this.body,
  });

  /// Stable name, for tests and de-duplication (e.g. `car-1:service:-7`).
  final String key;
  final DateTime when;
  final String title;
  final String body;

  @override
  String toString() => '$key @ $when';
}

/// Turns the garage into the notifications to schedule on the phone.
///
/// Phones can only wake us at a time, not at a km, so:
/// * date limits (service due dates, document expiries) are reminded a week
///   before and on the day — documents a month before as well;
/// * km limits depend on the odometer, so every evening we ask how far the
///   car went (the daily check-in). With a week of answers we know the
///   user's own pace and also warn a few days before the km limit arrives;
/// * with the daily check-in off, we only ask for a reading when the last
///   one gets old.
class ReminderPlanner {
  const ReminderPlanner({
    this.hour = 10,
    this.readingHour = 19,
    this.checkInDays = 10,
    this.max = 48,
  });

  /// Local hour for date reminders, and for odometer prompts (evening, when
  /// people are back home with the car).
  final int hour;
  final int readingHour;

  /// How many evenings ahead to schedule the check-in. Every app change
  /// reschedules, so this only matters if the app isn't opened for a while.
  final int checkInDays;

  /// Android limits pending alarms per app; stay well under it.
  final int max;

  /// Notification keys that should open the odometer entry when tapped.
  static bool asksForReading(String key) =>
      key.startsWith('daily:') || key.endsWith(':reading');

  List<ScheduledReminder> plan(GarageController garage) {
    final now = garage.now;
    final reminders = <ScheduledReminder>[];

    for (final vehicle in garage.vehicles) {
      final name = garage.displayName(vehicle);

      final visit = garage.planFor(vehicle)?.nextVisit;
      final dueDate = visit?.dueDate;
      if (visit != null && dueDate != null) {
        final when = PersianFormat.date(dueDate);
        for (final daysBefore in const [7, 0]) {
          reminders.add(
            ScheduledReminder(
              key: '${vehicle.id}:service:$daysBefore',
              when: _at(dueDate, -daysBefore, hour),
              title: daysBefore == 0
                  ? '$name امروز سرویس داره'
                  : 'یه هفته تا سرویس $name مونده',
              body:
                  'تا $when باید سرویس بشه، هر کدوم از کیلومتر یا تاریخ '
                  'زودتر برسه. تو کاریاد ببین چی‌ها رو باید عوض کنی.',
            ),
          );
        }
      }

      // The km limit, at the user's own measured pace. Only when it comes
      // before the date limit; otherwise the date reminders above cover it.
      final dueKm = visit?.dueKm;
      final pace = vehicle.learnedDailyKm;
      if (visit != null && dueKm != null && pace != null && pace > 0) {
        final last = vehicle.lastReading;
        final days = ((dueKm - last.km) / pace).ceil();
        final reach = _at(last.date, days < 0 ? 0 : days, 0);
        if (dueDate == null || reach.isBefore(dueDate)) {
          final km = PersianFormat.number(dueKm);
          for (final daysBefore in const [3, 0]) {
            reminders.add(
              ScheduledReminder(
                key: '${vehicle.id}:pace:$daysBefore',
                when: _at(reach, -daysBefore, hour),
                title: daysBefore == 0
                    ? '$name همین روزا به $km کیلومتر می‌رسه'
                    : 'حدود ۳ روز دیگه سرویس $name می‌رسه',
                body:
                    'با رانندگی این روزات حدود ${PersianFormat.date(reach)} '
                    'به $km کیلومتر می‌رسی. یه وقت تعویض‌روغنی بذار.',
              ),
            );
          }
        }
      }

      for (final document in VehicleDocument.values) {
        final expiry = vehicle.documentExpiry[document];
        if (expiry == null) continue;
        final date = PersianFormat.date(expiry);
        for (final daysBefore in const [30, 7, 0]) {
          reminders.add(
            ScheduledReminder(
              key: '${vehicle.id}:${document.name}:$daysBefore',
              when: _at(expiry, -daysBefore, hour),
              title: daysBefore == 0
                  ? '${document.nameFa} $name امروز تموم می‌شه'
                  : '${document.nameFa} $name '
                        '${PersianFormat.daysFromNow(daysBefore)} تموم می‌شه',
              body:
                  'اعتبارش تا $date هست. تمدیدش کردی؟ '
                  'تو کاریاد تاریخ جدید رو بزن.',
            ),
          );
        }
      }

      if (!garage.dailyCheckIn) {
        final staleAfter = vehicle.usage == VehicleUsage.work ? 7 : 14;
        var prompt = _at(vehicle.lastReading.date, staleAfter, readingHour);
        if (!prompt.isAfter(now)) prompt = _at(now, 1, readingHour);
        reminders.add(
          ScheduledReminder(
            key: '${vehicle.id}:reading',
            when: prompt,
            title: 'کیلومترشمار $name چند شده؟',
            body: 'یه عدد بزن که بدونیم سرویس بعدی کِی می‌رسه.',
          ),
        );
      }
    }

    if (garage.dailyCheckIn && garage.vehicles.isNotEmpty) {
      reminders.addAll(_checkIns(garage));
    }

    final upcoming = [
      for (final r in reminders)
        if (r.when.isAfter(now)) r,
    ]..sort((a, b) => a.when.compareTo(b.when));
    return upcoming.take(max).toList();
  }

  /// One question per evening for all cars together, so two cars don't
  /// mean two notifications. Tonight is skipped when every car already has
  /// today's number.
  List<ScheduledReminder> _checkIns(GarageController garage) {
    final now = garage.now;
    final hour = garage.dailyCheckInHour;
    final single = garage.vehicles.length == 1;
    final name = single ? garage.displayName(garage.vehicles.first) : null;
    final doneToday = garage.vehicles.every(garage.hasReadingToday);
    return [
      for (var day = doneToday ? 1 : 0; day <= checkInDays; day++)
        ScheduledReminder(
          key: 'daily:${_at(now, day, 0).toIso8601String().substring(0, 10)}',
          when: _at(now, day, hour),
          title: single
              ? 'امروز با $name چقدر رفتی؟'
              : 'امروز چقدر رانندگی کردی؟',
          body: day < checkInDays
              ? 'یه عدد بزن، حتی صفر. هر چی دقیق‌تر، یادآور سرویس به‌موقع‌تر.'
              : 'چند روزه سر نزدی؛ کیلومترشمار رو بزن که یادآورها عقب نمونن.',
        ),
    ];
  }

  static DateTime _at(DateTime day, int addDays, int hour) {
    final date = DateTime(day.year, day.month, day.day + addDays);
    return DateTime(date.year, date.month, date.day, hour);
  }
}

/// How the planned reminders reach the phone.
abstract interface class ReminderScheduler {
  /// Replaces every scheduled reminder with [reminders].
  Future<void> replaceAll(List<ScheduledReminder> reminders);
}

/// For platforms that can't schedule notifications (browsers).
class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  Future<void> replaceAll(List<ScheduledReminder> reminders) async {}
}

/// Keeps the phone's notifications in step with the garage: every change
/// (a reading, a service, a new date) reschedules them.
class ReminderSync {
  ReminderSync({
    required this.garage,
    required this.scheduler,
    this.planner = const ReminderPlanner(),
  });

  final GarageController garage;
  final ReminderScheduler scheduler;
  final ReminderPlanner planner;

  Future<void>? _running;
  bool _again = false;

  void start() {
    garage.addListener(_sync);
    _sync();
  }

  void dispose() => garage.removeListener(_sync);

  /// Runs one sync at a time; changes during a run trigger one more.
  void _sync() {
    if (!garage.isLoaded) return;
    if (_running != null) {
      _again = true;
      return;
    }
    _running = _run();
  }

  Future<void> _run() async {
    do {
      _again = false;
      final reminders = garage.remindersEnabled
          ? planner.plan(garage)
          : const <ScheduledReminder>[];
      try {
        await scheduler.replaceAll(reminders);
      } on Object {
        // Notifications are a convenience; the app works without them.
      }
    } while (_again);
    _running = null;
  }

  /// Completes when the current sync (if any) is done. For tests.
  Future<void> settled() async {
    while (_running != null) {
      await _running;
    }
  }
}
