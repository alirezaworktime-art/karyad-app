import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
import '../../domain/maintenance_planner.dart';

/// Colors and wording for a due status, shared by every screen so
/// "overdue" always looks the same.
class StatusStyle {
  const StatusStyle._(this.label, this.foreground, this.background);

  final String label;
  final Color foreground;
  final Color background;

  static StatusStyle of(DueStatus status) => switch (status) {
    DueStatus.overdue => const StatusStyle._(
      'گذشته',
      BrandColors.danger,
      BrandColors.dangerBg,
    ),
    DueStatus.dueSoon => const StatusStyle._(
      'نزدیکه',
      BrandColors.amberText,
      BrandColors.amberBg,
    ),
    DueStatus.ok => const StatusStyle._(
      'مرتبه',
      BrandColors.success,
      BrandColors.successBg,
    ),
  };
}

/// An icon for each catalog part, so a list of parts can be scanned by
/// shape instead of read line by line.
IconData partIcon(String partId) => switch (partId) {
  'engine_oil' => Icons.oil_barrel_outlined,
  'air_filter' => Icons.air,
  'cabin_filter' => Icons.ac_unit,
  'fuel_filter' || 'fuel_filter_in_tank' => Icons.local_gas_station_outlined,
  'filters_and_plugs' => Icons.filter_alt_outlined,
  'spark_plugs' => Icons.bolt,
  'timing_belt' ||
  'timing_and_accessory_belt' ||
  'accessory_belt' ||
  'belts' ||
  'timing_chain' => Icons.sync,
  'brake_fluid' => Icons.water_drop_outlined,
  'front_brake_pads' => Icons.album_outlined,
  'coolant' => Icons.thermostat,
  'manual_gearbox_oil' ||
  'automatic_gearbox_oil' ||
  'cvt_oil' ||
  'gearbox_oil' ||
  'differential_oil' => Icons.settings_outlined,
  'power_steering_fluid' => Icons.donut_large,
  'catalytic_converter' => Icons.eco_outlined,
  'battery' => Icons.battery_charging_full,
  'tire_rotation' => Icons.tire_repair,
  _ => Icons.build_outlined,
};

/// A part's icon in a soft rounded square tinted by its status.
class PartBadge extends StatelessWidget {
  const PartBadge({
    super.key,
    required this.partId,
    required this.status,
    this.size = 44,
  });

  final String partId;
  final DueStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.of(status);
    final ok = status == DueStatus.ok;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ok ? BrandColors.violetLight : style.background,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(
        partIcon(partId),
        size: size * 0.5,
        color: ok ? BrandColors.violet : style.foreground,
      ),
    );
  }
}

/// A small rounded status label: «گذشته»، «نزدیکه»، «مرتبه».
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final DueStatus status;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.of(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        style.label,
        style: TextStyle(
          color: style.foreground,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// White surface with a soft shadow instead of an outline, so sections
/// separate by depth rather than by boxes inside boxes.
class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = Colors.white,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;

  static const radius = 22.0;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F2A1A55),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Section heading with an optional hint on the far side.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              title,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: text.bodySmall?.copyWith(color: BrandColors.muted),
            ),
        ],
      ),
    );
  }
}
