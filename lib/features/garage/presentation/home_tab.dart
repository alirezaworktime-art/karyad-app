import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../core/config/links.dart';
import '../../../core/format/persian_format.dart';
import '../../../core/ui/responsive_body.dart';
import '../../catalog/domain/catalog.dart';
import '../application/garage_controller.dart';
import '../domain/maintenance_planner.dart';
import '../domain/vehicle.dart';
import 'document_actions.dart';
import 'emergency_sheet.dart';
import 'service_sheets.dart';
import 'vehicle_switcher.dart';
import 'widgets/car_illustration.dart';
import 'widgets/maintenance_visuals.dart';

/// What the user opens the app for: when the next service is, in km and
/// date they can check against the dashboard and calendar.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.controller});

  final GarageController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final vehicle = controller.activeVehicle;
        if (vehicle == null) return const SizedBox.shrink();
        final catalog = controller.catalog;
        final group = catalog.groupForModel(vehicle.modelId);
        final maker = group == null ? null : catalog.maker(group.makerId);
        final plan = controller.planFor(vehicle);
        String partName(String id) => catalog.part(id)?.nameFa ?? id;
        // Inspect-only items say so, so nobody pays for a replacement.
        String dueName(MaintenanceDue d) =>
            d.item.action == MaintenanceAction.inspect
            ? 'بازدید ${partName(d.partId)}'
            : partName(d.partId);

        final all = plan?.all ?? const <MaintenanceDue>[];
        int count(DueStatus s) => all.where((d) => d.status == s).length;
        void logVisit([List<String> parts = const []]) => showVisitSheet(
          context,
          controller: controller,
          vehicle: vehicle,
          preselected: parts,
        );
        void newReading() =>
            showReadingSheet(context, controller: controller, vehicle: vehicle);

        return ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _VehicleSwitcherButton(
                        name: controller.displayName(vehicle),
                        count: controller.vehicles.length,
                        // With one car there is nothing to switch to yet.
                        onPressed: () => controller.vehicles.length > 1
                            ? showVehicleSheet(context, controller)
                            : openAddVehicle(context, controller),
                      ),
                    ),
                  ),
                  _SosButton(
                    onPressed: () => showEmergencySheet(context, maker: maker),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _CarStage(
                vehicle: vehicle,
                name: controller.displayName(vehicle),
                makerName: maker?.nameFa,
                now: controller.now,
                overdue: count(DueStatus.overdue),
                dueSoon: count(DueStatus.dueSoon),
                ok: count(DueStatus.ok),
                onNewReading: newReading,
                onLogVisit: logVisit,
              ),
              if (kIsWeb) ...[
                const SizedBox(height: 12),
                const _GetTheAppBanner(),
              ],
              if (controller.readingIsStale(vehicle)) ...[
                const SizedBox(height: 12),
                _ReadingPrompt(onTap: newReading),
              ],
              for (final status in controller.documentsToRenew(vehicle)) ...[
                const SizedBox(height: 12),
                _DocumentAlert(
                  status: status,
                  onRenewed: () => pickDocumentExpiry(
                    context,
                    controller,
                    vehicle,
                    status.document,
                  ),
                ),
              ],
              if (plan?.nextVisit != null) ...[
                const SizedBox(height: 16),
                _NextVisitCard(
                  visit: plan!.nextVisit!,
                  odometerKm: plan.odometerKm,
                  learnedDailyKm: vehicle.learnedDailyKm,
                  now: controller.now,
                  dueName: dueName,
                  onDone: () => logVisit([
                    for (final d in plan.nextVisit!.items) d.partId,
                  ]),
                ),
              ],
              if (plan != null && plan.later.isNotEmpty) ...[
                const SizedBox(height: 24),
                const SectionTitle('بعدی‌ها', trailing: 'عوضش کردی؟ بزن روش'),
                Surface(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < plan.later.length; i++) ...[
                        if (i > 0) const Divider(indent: 72, endIndent: 16),
                        _LaterRow(
                          due: plan.later[i],
                          name: dueName(plan.later[i]),
                          odometerKm: plan.odometerKm,
                          onTap: () => logVisit([plan.later[i].partId]),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              const SectionTitle('بیمه و معاینه‌ی فنی'),
              Row(
                children: [
                  for (final document in VehicleDocument.values) ...[
                    if (document != VehicleDocument.values.first)
                      const SizedBox(width: 12),
                    Expanded(
                      child: _DocumentTile(
                        document: document,
                        status: controller
                            .documentsFor(vehicle)
                            .where((d) => d.document == document)
                            .firstOrNull,
                        onTap: () => pickDocumentExpiry(
                          context,
                          controller,
                          vehicle,
                          document,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (group != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.menu_book_outlined,
                        size: 16,
                        color: BrandColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'زمان‌ها طبق ${group.sourceFa}'
                          '${vehicle.usesSevereSchedule ? ' (شرایط سخت)' : ''}.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: BrandColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// "در ۷۲٬۰۰۰ کیلومتر یا تا ۱۵ اسفند ۱۴۰۵" style target, as parts.
String targetText(MaintenanceDue due, {bool short = false}) {
  final km = due.dueKm;
  final date = due.dueDate;
  if (km != null && date != null) {
    return short
        ? 'در ${PersianFormat.number(km)} · تا ${PersianFormat.monthYear(date)}'
        : 'در ${PersianFormat.km(km)} یا تا ${PersianFormat.date(date)}';
  }
  if (km != null) return 'در ${PersianFormat.number(km)}';
  return 'تا ${PersianFormat.monthYear(date!)}';
}

/// Shows which car is on screen; opens the list to switch or add one.
class _VehicleSwitcherButton extends StatelessWidget {
  const _VehicleSwitcherButton({
    required this.name,
    required this.count,
    required this.onPressed,
  });

  final String name;
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const StadiumBorder(),
      child: InkWell(
        key: const Key('vehicle-switcher'),
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 10, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  count > 1 ? Icons.directions_car_filled : Icons.add,
                  size: 20,
                  color: BrandColors.violet,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    count > 1
                        ? '$name · ${PersianFormat.number(count)} ماشین'
                        : 'افزودن ماشین',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: BrandColors.ink,
                    ),
                  ),
                ),
                if (count > 1)
                  const Icon(
                    Icons.expand_more,
                    size: 20,
                    color: BrandColors.muted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SosButton extends StatelessWidget {
  const _SosButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: BrandColors.dangerBg,
        foregroundColor: BrandColors.danger,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        textStyle: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
      icon: const Icon(Icons.car_crash_outlined, size: 20),
      label: const Text('امداد'),
    );
  }
}

/// The car on a dark "stage", its odometer, a health summary and the two
/// things people do most: enter a reading, log a service.
class _CarStage extends StatelessWidget {
  const _CarStage({
    required this.vehicle,
    required this.name,
    required this.makerName,
    required this.now,
    required this.overdue,
    required this.dueSoon,
    required this.ok,
    required this.onNewReading,
    required this.onLogVisit,
  });

  final Vehicle vehicle;
  final String name;
  final String? makerName;
  final DateTime now;
  final int overdue;
  final int dueSoon;
  final int ok;
  final VoidCallback onNewReading;
  final VoidCallback onLogVisit;

  @override
  Widget build(BuildContext context) {
    final reading = vehicle.lastReading;
    final daysAgo = MaintenancePlanner.daysBetween(reading.date, now);
    final light = Colors.white.withValues(alpha: 0.72);
    return Container(
      decoration: BoxDecoration(
        color: BrandColors.stage,
        borderRadius: BorderRadius.circular(28),
      ),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (makerName != null)
                      Text(
                        '$makerName · ${vehicle.color.nameFa}',
                        style: TextStyle(color: light, fontSize: 13),
                      ),
                  ],
                ),
              ),
              _HealthDots(overdue: overdue, dueSoon: dueSoon, ok: ok),
            ],
          ),
          const SizedBox(height: 6),
          // A soft floor under the car gives it somewhere to stand.
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: 240,
                height: 26,
                margin: const EdgeInsets.only(bottom: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: const BorderRadius.all(
                    Radius.elliptical(120, 13),
                  ),
                ),
              ),
              CarIllustration(
                bodyType: vehicle.shape,
                color: Color(vehicle.color.argb),
                taxiSign: vehicle.usage == VehicleUsage.work,
                width: 260,
                semanticLabel: '$name ${vehicle.color.nameFa}',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'کیلومترشمار',
                      style: TextStyle(color: light, fontSize: 12),
                    ),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: PersianFormat.number(reading.km),
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.2,
                            ),
                          ),
                          TextSpan(
                            text: '  کیلومتر',
                            style: TextStyle(color: light, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'ثبت شده ${PersianFormat.daysFromNow(-daysAgo)}',
                      style: TextStyle(color: light, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StageAction(
                  icon: Icons.speed,
                  label: 'ثبت کیلومتر',
                  onTap: onNewReading,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StageAction(
                  icon: Icons.build_circle_outlined,
                  label: 'ثبت سرویس',
                  onTap: onLogVisit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StageAction extends StatelessWidget {
  const _StageAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three counters: overdue, due soon, fine.
class _HealthDots extends StatelessWidget {
  const _HealthDots({
    required this.overdue,
    required this.dueSoon,
    required this.ok,
  });

  final int overdue;
  final int dueSoon;
  final int ok;

  @override
  Widget build(BuildContext context) {
    Widget dot(int n, Color color, String label) => Semantics(
      label: '${PersianFormat.number(n)} $label',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsetsDirectional.only(start: 6),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              PersianFormat.number(n),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (overdue > 0)
          dot(overdue, const Color(0xFFFF7A6B), 'کار عقب‌افتاده'),
        if (dueSoon > 0) dot(dueSoon, BrandColors.amber, 'کار نزدیک'),
        dot(ok, const Color(0xFF5FD39A), 'کار مرتب'),
      ],
    );
  }
}

class _ReadingPrompt extends StatelessWidget {
  const _ReadingPrompt({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Surface(
      color: BrandColors.amberBg,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          const Icon(Icons.speed, color: BrandColors.amberText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'کیلومترشمار الان چنده؟',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  'یه عدد بنویس که یادآورها دقیق بمونن.',
                  style: text.bodySmall?.copyWith(color: BrandColors.amberText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              minimumSize: const Size(72, 44),
              backgroundColor: BrandColors.amberText,
            ),
            child: const Text('ثبت'),
          ),
        ],
      ),
    );
  }
}

class _NextVisitCard extends StatelessWidget {
  const _NextVisitCard({
    required this.visit,
    required this.odometerKm,
    required this.learnedDailyKm,
    required this.now,
    required this.dueName,
    required this.onDone,
  });

  final ServiceVisit visit;
  final int odometerKm;
  final double? learnedDailyKm;
  final DateTime now;
  final String Function(MaintenanceDue) dueName;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final status = visit.status;
    final style = StatusStyle.of(status);
    final heading = switch (status) {
      DueStatus.overdue => 'وقت سرویس رسیده',
      DueStatus.dueSoon => 'سرویس نزدیکه',
      DueStatus.ok => 'سرویس بعدی',
    };
    final km = visit.dueKm;
    final date = visit.dueDate;
    final lead = visit.lead;
    final pace = learnedDailyKm;
    final kmLeft = km == null ? null : km - odometerKm;
    final accent = status == DueStatus.ok
        ? BrandColors.violet
        : style.foreground;

    return Surface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  heading,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (kmLeft != null && kmLeft > 0)
                Flexible(
                  child: Text(
                    '${PersianFormat.km(kmLeft)} مونده',
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: BrandColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (km != null)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'در ',
                    style: text.titleMedium?.copyWith(color: BrandColors.muted),
                  ),
                  TextSpan(
                    text: PersianFormat.number(km),
                    style: text.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: BrandColors.ink,
                      height: 1.15,
                    ),
                  ),
                  TextSpan(
                    text: ' کیلومتر',
                    style: text.titleMedium?.copyWith(color: BrandColors.muted),
                  ),
                ],
              ),
            )
          else if (date != null)
            Text(
              'تا ${PersianFormat.date(date)}',
              style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          if (km != null && date != null)
            Text.rich(
              TextSpan(
                text: 'یا تا ',
                style: text.bodyMedium?.copyWith(color: BrandColors.muted),
                children: [
                  TextSpan(
                    text: PersianFormat.date(date),
                    style: const TextStyle(
                      color: BrandColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const TextSpan(text: ' — هر کدوم زودتر'),
                ],
              ),
            ),
          if (lead.periodKm != null) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: lead.kmProgress(odometerKm),
                minHeight: 10,
                color: accent,
                backgroundColor: BrandColors.violetDivider,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _progressText(lead, kmLeft, pace, date),
              style: text.bodySmall?.copyWith(color: BrandColors.muted),
            ),
          ],
          const SizedBox(height: 16),
          for (final d in visit.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  PartBadge(partId: d.partId, status: d.status, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      dueName(d),
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onDone,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('سرویس رو انجام دادم'),
            ),
          ),
        ],
      ),
    );
  }

  String _progressText(
    MaintenanceDue lead,
    int? kmLeft,
    double? pace,
    DateTime? date,
  ) {
    if (kmLeft != null && kmLeft <= 0) {
      return '${PersianFormat.km(-kmLeft)} از موعد گذشته';
    }
    if (date != null && MaintenancePlanner.daysBetween(now, date) <= 0) {
      return 'تاریخش گذشته؛ حتی اگه کم رفتی، وقت سرویسه.';
    }
    final used = odometerKm - lead.periodStartKm;
    final base =
        '${PersianFormat.number(used < 0 ? 0 : used)} از '
        '${PersianFormat.km(lead.periodKm!)} این دوره طی شده';
    if (kmLeft != null && pace != null && pace > 0) {
      return '$base · حدود ${PersianFormat.roughDuration((kmLeft / pace).round())} دیگه';
    }
    return base;
  }
}

class _LaterRow extends StatelessWidget {
  const _LaterRow({
    required this.due,
    required this.name,
    required this.odometerKm,
    required this.onTap,
  });

  final MaintenanceDue due;
  final String name;
  final int odometerKm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = StatusStyle.of(due.status);
    final ok = due.status == DueStatus.ok;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            PartBadge(partId: due.partId, status: due.status),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    targetText(due, short: true),
                    style: text.bodySmall?.copyWith(
                      color: ok ? BrandColors.muted : style.foreground,
                      fontWeight: ok ? FontWeight.w400 : FontWeight.w700,
                    ),
                  ),
                  if (due.periodKm != null) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: due.kmProgress(odometerKm),
                        minHeight: 4,
                        color: ok ? BrandColors.violet : style.foreground,
                        backgroundColor: BrandColors.violetDivider,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!ok) ...[
              const SizedBox(width: 10),
              StatusPill(status: due.status),
            ],
          ],
        ),
      ),
    );
  }
}

/// Insurance or inspection running out soon, or already expired.
class _DocumentAlert extends StatelessWidget {
  const _DocumentAlert({required this.status, required this.onRenewed});

  final DocumentStatus status;
  final VoidCallback onRenewed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final expired = status.expired;
    final foreground = expired ? BrandColors.danger : BrandColors.amberText;
    final title = expired
        ? '${status.document.nameFa} تموم شده'
        : status.daysLeft == 0
        ? '${status.document.nameFa} امروز تموم می‌شه'
        : '${status.document.nameFa} ${PersianFormat.daysFromNow(status.daysLeft)} تموم می‌شه';
    return Surface(
      color: expired ? BrandColors.dangerBg : BrandColors.amberBg,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: [
          Icon(documentIcon(status.document), color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: foreground,
                  ),
                ),
                Text(
                  'اعتبار تا ${PersianFormat.date(status.expiry)}',
                  style: text.bodySmall?.copyWith(color: foreground),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onRenewed, child: const Text('تمدید کردم')),
        ],
      ),
    );
  }
}

/// One document as a tile: big days-left number, or a prompt to add it.
class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.document,
    required this.status,
    required this.onTap,
  });

  final VehicleDocument document;
  final DocumentStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final status = this.status;
    final Color accent;
    final String value;
    final String caption;
    if (status == null) {
      accent = BrandColors.violet;
      value = 'ثبت کن';
      caption = 'تاریخ تموم شدنش رو بزن';
    } else if (status.expired) {
      accent = BrandColors.danger;
      value = 'تموم شده';
      caption = PersianFormat.date(status.expiry);
    } else {
      accent = status.daysLeft <= 30 ? BrandColors.amberText : BrandColors.ink;
      value = '${PersianFormat.roughDuration(status.daysLeft)} مونده';
      caption = 'تا ${PersianFormat.date(status.expiry)}';
    }
    return Surface(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: BrandColors.violetLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  documentIcon(document),
                  size: 20,
                  color: BrandColors.violet,
                ),
              ),
              const Spacer(),
              Icon(
                status == null ? Icons.add : Icons.edit_outlined,
                size: 18,
                color: BrandColors.muted,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            document.nameFa,
            style: text.bodySmall?.copyWith(color: BrandColors.muted),
          ),
          Text(
            value,
            style: text.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(color: BrandColors.muted),
          ),
        ],
      ),
    );
  }
}

/// On the website: notifications need the Android app.
class _GetTheAppBanner extends StatelessWidget {
  const _GetTheAppBanner();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Surface(
      color: BrandColors.violetLight,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          const Icon(Icons.android, color: BrandColors.violet),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'اپ اندروید رو نصب کن تا هر شب و قبل از سرویس خبرت کنیم.',
              style: text.bodyMedium?.copyWith(color: BrandColors.violetDark),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => launchUrl(Links.androidApk),
            style: FilledButton.styleFrom(minimumSize: const Size(72, 44)),
            child: const Text('دانلود'),
          ),
        ],
      ),
    );
  }
}
