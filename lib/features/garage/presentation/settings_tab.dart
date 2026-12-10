import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../core/config/links.dart';
import '../../../core/format/persian_format.dart';
import '../../../core/ui/responsive_body.dart';
import '../../catalog/domain/catalog.dart';
import '../application/garage_controller.dart';
import 'document_actions.dart';
import 'vehicle_switcher.dart';
import '../domain/vehicle.dart';
import 'widgets/car_illustration.dart';
import 'widgets/maintenance_visuals.dart';

/// Settings: the car, its oil, its documents, and starting over.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key, required this.controller});

  final GarageController controller;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final label = text.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final vehicle = controller.activeVehicle;
        if (vehicle == null) return const SizedBox.shrink();
        final model = controller.catalog.model(vehicle.modelId);

        final gearboxes = controller.transmissionChoices(vehicle.modelId);

        return ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Text(
                'تنظیمات',
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              Surface(
                key: const Key('rename-vehicle'),
                onTap: () => _rename(context, vehicle),
                padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
                child: Row(
                  children: [
                    Container(
                      width: 96,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: BrandColors.stage,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: CarIllustration(
                        bodyType: vehicle.shape,
                        color: Color(vehicle.color.argb),
                        taxiSign: vehicle.usage == VehicleUsage.work,
                        width: 84,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            controller.displayName(vehicle),
                            style: text.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            vehicle.nickname == null
                                ? 'یه اسم براش بذار، مثلاً «ماشین بابا»'
                                : model?.nameFa ?? '',
                            style: text.bodySmall?.copyWith(
                              color: BrandColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_outlined, color: BrandColors.violet),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionTitle('ماشین'),
              Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('رنگ', style: label),
                    const SizedBox(height: 12),
                    _ColorSwatches(
                      selected: vehicle.color,
                      onSelected: (c) =>
                          controller.updateVehicle(vehicle.id, color: c),
                    ),
                    if (gearboxes.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text('گیربکس', style: label),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<Transmission>(
                          showSelectedIcon: false,
                          segments: [
                            for (final t in gearboxes)
                              ButtonSegment(value: t, label: Text(t.nameFa)),
                          ],
                          selected: {vehicle.transmission},
                          onSelectionChanged: (s) => controller.updateVehicle(
                            vehicle.id,
                            transmission: s.first,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Divider(height: 24),
                    _SettingSwitch(
                      icon: Icons.local_taxi_outlined,
                      title: 'مسافرکشی می‌کنم',
                      subtitle: 'سرویس‌ها طبق «شرایط سخت» کارخونه',
                      value: vehicle.usage == VehicleUsage.work,
                      onChanged: (v) => controller.updateVehicle(
                        vehicle.id,
                        usage: v ? VehicleUsage.work : VehicleUsage.personal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionTitle('روغن موتور'),
              _OilSettings(controller: controller, vehicle: vehicle),
              const SizedBox(height: 24),
              const SectionTitle('اعلان‌ها'),
              Surface(
                child: kIsWeb
                    ? _SettingRow(
                        icon: Icons.notifications_off_outlined,
                        title: 'رو سایت اعلان نداریم',
                        subtitle:
                            'برای اینکه هر شب و به‌موقع یادت بندازیم، اپ اندرویدش رو نصب کن.',
                        trailing: TextButton(
                          onPressed: () => launchUrl(Links.androidApk),
                          child: const Text('دانلود'),
                        ),
                      )
                    : Column(
                        children: [
                          _SettingSwitch(
                            key: const Key('reminders-switch'),
                            icon: Icons.notifications_active_outlined,
                            title: 'با اعلان یادم بنداز',
                            subtitle:
                                'یه هفته قبل از سرویس، و قبل از تموم شدن '
                                'بیمه و معاینه',
                            value: controller.remindersEnabled,
                            onChanged: controller.setRemindersEnabled,
                          ),
                          if (controller.remindersEnabled) ...[
                            const Divider(height: 24),
                            _SettingSwitch(
                              key: const Key('daily-checkin-switch'),
                              icon: Icons.nightlight_outlined,
                              title: 'هر شب بپرس امروز چقدر رفتم',
                              subtitle:
                                  'با یه عدد در روز، یادآور سرویس درست '
                                  'چند روز قبلش میاد',
                              value: controller.dailyCheckIn,
                              onChanged: controller.setDailyCheckIn,
                            ),
                            if (controller.dailyCheckIn)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: PopupMenuButton<int>(
                                  key: const Key('daily-checkin-hour'),
                                  initialValue: controller.dailyCheckInHour,
                                  onSelected: controller.setDailyCheckInHour,
                                  itemBuilder: (_) => [
                                    for (final h in const [
                                      17,
                                      18,
                                      19,
                                      20,
                                      21,
                                      22,
                                      23,
                                    ])
                                      PopupMenuItem(
                                        value: h,
                                        child: Text(
                                          'ساعت ${PersianFormat.number(h)}',
                                        ),
                                      ),
                                  ],
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 4,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.schedule,
                                          size: 18,
                                          color: BrandColors.violet,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'ساعت ${PersianFormat.number(controller.dailyCheckInHour)}',
                                          style: const TextStyle(
                                            color: BrandColors.violet,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
              ),
              const SizedBox(height: 24),
              const SectionTitle(
                'بیمه و معاینه‌ی فنی',
                trailing: 'یه ماه قبلش خبرت می‌کنیم',
              ),
              Surface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final document in VehicleDocument.values) ...[
                      if (document != VehicleDocument.values.first)
                        const Divider(indent: 68, endIndent: 16),
                      _DocumentTile(
                        controller: controller,
                        vehicle: vehicle,
                        document: document,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: () => openAddVehicle(context, controller),
                icon: const Icon(Icons.add),
                label: const Text('یه ماشین دیگه اضافه کن'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                key: const Key('remove-vehicle'),
                onPressed: () => _confirmRemove(context, vehicle),
                style: TextButton.styleFrom(
                  foregroundColor: BrandColors.danger,
                  minimumSize: const Size(64, 48),
                ),
                icon: const Icon(Icons.delete_outline),
                label: Text('حذف ${controller.displayName(vehicle)}'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _rename(BuildContext context, Vehicle vehicle) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(initial: vehicle.nickname ?? ''),
    );
    if (name != null) await controller.renameVehicle(vehicle.id, name);
  }

  Future<void> _confirmRemove(BuildContext context, Vehicle vehicle) async {
    final last = controller.vehicles.length == 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${controller.displayName(vehicle)} پاک بشه؟'),
        content: Text(
          last
              ? 'ماشین و همه‌ی سوابقش از این گوشی پاک می‌شه و برنمی‌گرده. بعدش از اول شروع می‌کنی.'
              : 'این ماشین و همه‌ی سوابقش از این گوشی پاک می‌شه و برنمی‌گرده. بقیه‌ی ماشین‌ها سر جاشون می‌مونن.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('نه'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: BrandColors.danger),
            child: const Text('پاک کن'),
          ),
        ],
      ),
    );
    if (ok ?? false) await controller.removeVehicle(vehicle.id);
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _field = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اسم ماشین'),
      content: TextField(
        key: const Key('vehicle-name'),
        controller: _field,
        autofocus: true,
        maxLength: 24,
        onSubmitted: (v) => Navigator.of(context).pop(v),
        decoration: const InputDecoration(
          hintText: 'خالی بذاری، اسم مدل نشون داده می‌شه',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('بی‌خیال'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_field.text),
          child: const Text('ذخیره'),
        ),
      ],
    );
  }
}

/// The car colors as round swatches; the chosen one carries a check.
class _ColorSwatches extends StatelessWidget {
  const _ColorSwatches({required this.selected, required this.onSelected});

  final CarColor selected;
  final ValueChanged<CarColor> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final c in CarColor.values)
          Semantics(
            label: c.nameFa,
            selected: c == selected,
            button: true,
            excludeSemantics: true,
            child: Tooltip(
              message: c.nameFa,
              child: InkResponse(
                onTap: () => onSelected(c),
                radius: 26,
                child: Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c == selected
                          ? BrandColors.violet
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(c.argb),
                      shape: BoxShape.circle,
                      border: Border.all(color: BrandColors.violetBorder),
                    ),
                    child: c == selected
                        ? Icon(
                            Icons.check,
                            size: 18,
                            color: Color(c.argb).computeLuminance() > 0.5
                                ? BrandColors.ink
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Icon badge, title and explanation: the shape every setting row shares.
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: BrandColors.violetLight,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 20, color: BrandColors.violet),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                subtitle,
                style: text.bodySmall?.copyWith(color: BrandColors.muted),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class _SettingSwitch extends StatelessWidget {
  const _SettingSwitch({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: _SettingRow(
          icon: icon,
          title: title,
          subtitle: subtitle,
          trailing: Switch(value: value, onChanged: onChanged),
        ),
      ),
    );
  }
}

/// Oil type, or the user's own interval when their mechanic gave one.
class _OilSettings extends StatelessWidget {
  const _OilSettings({required this.controller, required this.vehicle});

  final GarageController controller;
  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final custom = vehicle.oilIntervalKm;
    // No factory schedule to fall back to: the user's number is the only one.
    if (vehicle.modelId == Catalog.otherModelId) {
      return Surface(
        key: const Key('other-oil-interval-tile'),
        onTap: () => _editInterval(context),
        child: _SettingRow(
          icon: Icons.oil_barrel_outlined,
          title:
              'هر ${PersianFormat.km(custom ?? Catalog.otherGroup.items.first.normal!.km!)}',
          subtitle: 'عددی که خودت دادی؛ هر وقت خواستی عوضش کن',
          trailing: const Icon(Icons.edit_outlined, color: BrandColors.violet),
        ),
      );
    }
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingSwitch(
            key: const Key('custom-oil-switch'),
            icon: Icons.tune,
            title: 'فاصله‌ی تعویض رو خودم تعیین می‌کنم',
            subtitle: custom == null
                ? 'مثلاً اگه تعمیرکار گفته هر ۶٬۰۰۰ کیلومتر'
                : 'هر ${PersianFormat.km(custom)}',
            value: custom != null,
            onChanged: (on) => on
                ? _editInterval(context)
                : controller.setOilInterval(vehicle.id, null),
          ),
          if (custom != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _editInterval(context),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('عوض کردن عدد'),
              ),
            )
          else ...[
            const Divider(height: 28),
            Text(
              'نوع روغن',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            SegmentedButton<OilType>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: OilType.mineral, label: Text('معدنی')),
                ButtonSegment(
                  value: OilType.semiSynthetic,
                  label: Text('نیمه‌سنتتیک'),
                ),
                ButtonSegment(
                  value: OilType.fullSynthetic,
                  label: Text('تمام‌سنتتیک'),
                ),
              ],
              selected: {vehicle.oilType},
              onSelectionChanged: (s) =>
                  controller.updateVehicle(vehicle.id, oilType: s.first),
            ),
            const SizedBox(height: 6),
            Text(
              'نمی‌دونی؟ از تعویض‌روغنی بپرس؛ روغن معدنی زودتر عوض می‌شه.',
              style: text.bodySmall?.copyWith(color: BrandColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editInterval(BuildContext context) async {
    final km = await showDialog<int>(
      context: context,
      builder: (_) => _OilIntervalDialog(initial: vehicle.oilIntervalKm),
    );
    if (km != null) await controller.setOilInterval(vehicle.id, km);
  }
}

class _OilIntervalDialog extends StatefulWidget {
  const _OilIntervalDialog({required this.initial});

  final int? initial;

  @override
  State<_OilIntervalDialog> createState() => _OilIntervalDialogState();
}

class _OilIntervalDialogState extends State<_OilIntervalDialog> {
  late final _field = TextEditingController(
    text: widget.initial == null ? '' : PersianFormat.number(widget.initial!),
  );
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _save() {
    final km = PersianFormat.parseInt(_field.text);
    if (km == null ||
        km < GarageController.minOilIntervalKm ||
        km > GarageController.maxOilIntervalKm) {
      setState(
        () => _error =
            'عددی بین ${PersianFormat.number(GarageController.minOilIntervalKm)} '
            'و ${PersianFormat.number(GarageController.maxOilIntervalKm)} بنویس',
      );
      return;
    }
    Navigator.of(context).pop(km);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('هر چند کیلومتر روغن عوض بشه؟'),
      content: TextField(
        key: const Key('oil-interval'),
        controller: _field,
        autofocus: true,
        keyboardType: TextInputType.number,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          hintText: '۶٬۰۰۰',
          suffixText: 'کیلومتر',
          errorText: _error,
          errorMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('بی‌خیال'),
        ),
        FilledButton(onPressed: _save, child: const Text('ثبت')),
      ],
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.controller,
    required this.vehicle,
    required this.document,
  });

  final GarageController controller;
  final Vehicle vehicle;
  final VehicleDocument document;

  @override
  Widget build(BuildContext context) {
    final expiry = vehicle.documentExpiry[document];
    return ListTile(
      key: Key('document-${document.name}'),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: BrandColors.violetLight,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          documentIcon(document),
          size: 20,
          color: BrandColors.violet,
        ),
      ),
      title: Text(document.nameFa),
      subtitle: Text(
        expiry == null ? 'ثبت نشده' : 'اعتبار تا ${PersianFormat.date(expiry)}',
      ),
      trailing: expiry == null
          ? const Icon(Icons.add, color: BrandColors.violet)
          : IconButton(
              tooltip: 'پاک کردن تاریخ',
              icon: const Icon(Icons.close),
              onPressed: () =>
                  controller.setDocumentExpiry(vehicle.id, document, null),
            ),
      onTap: () => pickDocumentExpiry(context, controller, vehicle, document),
    );
  }
}
