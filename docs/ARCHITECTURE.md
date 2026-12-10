# Architecture

## Principles

1. **Local-first.** All user data lives on the device. Reminders, history
   and the catalog work with no network. The backend only adds fresher
   catalog data and update notices.
2. **Feature folders, layered inside.** Each feature under `lib/features/`
   has up to four layers, and dependencies point inward only:
   - `domain/` — pure Dart models and rules. No Flutter imports. Fully unit
     tested. Example: `MaintenancePlanner` decides what is due.
   - `data/` — storage and loading (`GarageRepository`,
     `CatalogRepository`). Interfaces first, so engines can change.
   - `application/` — state and use cases (`GarageController`, a
     `ChangeNotifier`). Screens call it; it calls repositories.
   - `presentation/` — widgets only. No storage or business rules.
3. **Few dependencies.** Flutter SDK plus small, stable packages
   (`shared_preferences`, `shamsi_date`, `url_launcher`). Every new package
   needs a reason in its PR.
4. **Persian and RTL by default.** Locale `fa_IR`, Vazirmatn font (bundled,
   OFL licensed), Solar Hijri dates and Persian digits via
   `core/format/persian_format.dart`. Use direction-aware icons
   (`arrow_back`, `chevron_right`), which mirror automatically in RTL.

## Layout

```
lib/
  main.dart                     wires repositories → controller → app
  app/                          MaterialApp, theme (brand colors)
  core/format/                  Persian numbers and Jalali dates
  features/
    catalog/
      domain/catalog.dart       catalog model + JSON parsing (schema v1)
      data/catalog_repository   bundled asset loader
    garage/
      domain/vehicle.dart       Vehicle, OdometerReading, ServiceRecord
      domain/maintenance_planner.dart   what is due, and how urgent
      data/garage_repository    shared-preferences storage with backup copy
      application/garage_controller.dart
      presentation/             onboarding, home, sheets
assets/
  catalog/maintenance-catalog.json   copy of karyad-backend's catalog
  fonts/                              Vazirmatn
test/                           mirrors lib/
```

## Scheduling rules

The app never guesses the odometer. Every reminder is an absolute target the
user can check against the dashboard and the calendar.

- **Targets, not countdowns.** Each item is due «در X کیلومتر یا تا تاریخ Y»,
  whichever comes first.
- **History first.** Logged item → due = last km + interval, last date +
  months.
- **No history → factory schedule.** Km follow the manufacturer's milestones
  from 0 (an 80,000 km belt on a 62,000 km car is due at 80,000); months
  count from the day the car was added.
- **Oil sticker.** At onboarding, or when logging an oil change, the user
  may type the number on the oil-change sticker. It is stored on the record
  (`nextDueKm`) and is the oil target as given; interval settings only
  apply from the next change.
- **Gearbox.** Each car has a transmission (manual by default). Gearbox-oil
  items for another transmission are skipped. Onboarding and settings ask
  only when the car's group has an automatic or CVT item.
- **Odometer readings.** The user types the dashboard value (prompted every
  14 days, 7 for work cars). From two or more readings a week apart the app
  learns km/day and adds «حدود ۳ هفته دیگر»; it never asks for km/day.
- **Visits.** Items due within 2,000 km (or 45 days for time-only items) of
  the most urgent one are grouped into the next visit, logged together.
  The visit's target comes from items with a recorded basis (sticker or
  logged service) or that are already overdue, when it has any;
  factory-milestone estimates join it but never pull a known target
  earlier. The visit's lead (first item, progress bar) is one of those.
- **Severe schedule.** Work use (taxi, ride-hailing) → severe intervals for
  every item, falling back to normal values where severe ones are missing.
  Mineral / semi-synthetic oil → severe oil interval, capped at 5,000 /
  7,000 km.
- **Own oil interval.** The user may set the oil interval themselves (in
  settings, or by typing the new sticker number when logging an oil change:
  interval = sticker − km). It replaces both the factory figure and the
  oil-type cap; clearing it restores them. Accepted: 1,000–30,000 km.
- **Documents.** Third-party insurance and technical inspection expiry
  dates (entered in Solar Hijri) show on home; within 30 days of expiry, or
  after it, an alert with «تمدید کردم» appears at the top.
- **Status.** Overdue when km or date passed; «نزدیک» within 1,000 km or
  30 days.

## Cars outside the catalog

`Catalog.otherModelId` («ماشینم تو فهرست نیست») is a built-in group with
only the engine oil. Such a car is added with a name, a body shape and the
user's own oil interval (required, since there is no factory figure);
documents work as for any car. Adding real brands later only means new
catalog groups.

## Reminders (notifications)

`features/reminders` turns the garage into phone notifications:
`ReminderPlanner` (pure) lists them, `ReminderSync` reschedules on every
change, and `LocalNotificationScheduler` (Android, flutter_local_notifications,
inexact alarms) shows them. Browsers can't schedule notifications, so the
web uses a no-op scheduler.

- Service due date: a week before and on the day, at 10:00.
- Insurance / inspection: 30 days, 7 days and the day before, at 10:00.
- Daily check-in (on by default, 21:00, hour adjustable): one
  notification per evening for all cars, "how far did you drive today?",
  scheduled 10 evenings ahead and skipped tonight once every car has
  today's number. Tapping it opens the entry sheet (`AppIntents`).
  Today's distance is added to the last reading from before today.
- Km limit by pace: `Vehicle.learnedDailyKm` (the user's own readings,
  last 60 days if they span a week) predicts the day the km target is
  reached; 3 days before and on that day, only when it comes before the
  date limit. No week of readings, no prediction.
- With the check-in off: an odometer prompt when the last reading is
  14 days old (7 for work cars), at 19:00.
- At most 48 pending, soonest first; past times are dropped.

## Several cars

`GarageData.activeVehicleId` names the car every screen shows. Adding a car
reuses the onboarding steps (without the welcome) and makes the new car
active; the header button on home switches cars. Removing a car deletes its
records; removing the last one starts over.

## Writing style

UI text is casual spoken Persian («رو»، «می‌شه»، «اگه»), short, and talks
to the user directly. Tab names and part names stay in standard form.

## Visual language

- Shared pieces live in `presentation/widgets/maintenance_visuals.dart`:
  `StatusStyle` (overdue/soon/fine colors and labels), `partIcon`,
  `PartBadge`, `StatusPill`, `Surface` (white card with a soft shadow,
  no outline) and `SectionTitle`. New screens use them rather than
  restyling Material defaults one by one.
- The car stands on a dark violet "stage" (`BrandColors.stage`) on the
  home and welcome screens; everything else is white surfaces on the
  tinted background.
- `screenshots/` renders the main screens to PNG (`flutter test
  screenshots --update-goldens`). The Screens workflow does this on
  `ui/**` branches and pushes the images to `ci-logs/screens-<branch>`,
  so a redesign can be reviewed without a phone.

## Performance

`perf.yml` (runs on `perf/**` branches or by hand) measures scrolling:
frame build/raster times on an Android emulator in profile mode (with a
plain-list control, since the emulator's software GPU sets a high floor),
and web frame intervals in headless Chrome for the CanvasKit and Wasm
builds. Long lists are built lazily with slivers; the web ships the Wasm
build.

## Storage safety

The garage is one JSON document with a copy of the previous save. If the
current document cannot be read, the previous one loads, the unreadable
text is kept under `garage.v1.unreadable`, and the next save does not copy
it over the good backup. If neither can be read the app starts fresh
rather than hanging.

## Catalog sync

The catalog's source of truth is `karyad-backend/catalog/`. Copy the file
into `assets/catalog/` when it changes; `test/features/catalog` fails if the
copy no longer parses.

## Next modules

- Local notifications for due items (`flutter_local_notifications`).
- Driver ledger (income, fuel, commission, net per hour) for work mode.
- Insurance, technical inspection and traffic-plan reminders.
- Service-history PDF for selling the car.
