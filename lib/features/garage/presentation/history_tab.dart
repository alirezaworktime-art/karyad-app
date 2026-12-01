import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/format/persian_format.dart';
import '../../../core/ui/responsive_body.dart';
import '../application/garage_controller.dart';
import 'widgets/maintenance_visuals.dart';

/// Every logged visit, newest first, with costs.
class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key, required this.controller});

  final GarageController controller;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final vehicle = controller.activeVehicle;
        if (vehicle == null) return const SizedBox.shrink();
        final visits = controller.visitsFor(vehicle.id);
        final total = visits
            .map((v) => v.costRial ?? 0)
            .fold<int>(0, (a, b) => a + b);

        return ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Text(
                'سوابق سرویس',
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'هر سرویسی ثبت کنی اینجا می‌مونه؛ موقع فروش ماشین به خریدار نشونش بده.',
                style: text.bodyMedium?.copyWith(color: BrandColors.muted),
              ),
              const SizedBox(height: 16),
              if (visits.isEmpty)
                Surface(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: BrandColors.violetLight,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Icon(
                          Icons.history,
                          size: 32,
                          color: BrandColors.violet,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'هنوز سرویسی ثبت نشده',
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'هر بار روغن عوض کردی یا تعمیرگاه رفتی، تو صفحه‌ی «خانه» «سرویس رو انجام دادم» رو بزن.',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(
                          color: BrandColors.muted,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: _Stat(
                        label: 'سرویس ثبت‌شده',
                        value: PersianFormat.number(visits.length),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Stat(
                        label: 'جمع هزینه‌ها',
                        value: total > 0
                            ? '${PersianFormat.number(total ~/ 10)} تومان'
                            : '—',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              for (var i = 0; i < visits.length; i++)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Timeline rail: a dot per visit, joined by a line.
                      SizedBox(
                        width: 24,
                        child: Column(
                          children: [
                            const SizedBox(height: 20),
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: i == 0
                                    ? BrandColors.violet
                                    : BrandColors.violetBorder,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (i < visits.length - 1)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: BrandColors.violetBorder,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Surface(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              16,
                              14,
                              4,
                              14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        PersianFormat.date(visits[i].date),
                                        style: text.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        visits[i].costRial == null
                                            ? PersianFormat.km(visits[i].km)
                                            : '${PersianFormat.km(visits[i].km)} · '
                                                  '${PersianFormat.number(visits[i].costRial! ~/ 10)} تومان',
                                        style: text.bodySmall?.copyWith(
                                          color: BrandColors.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          for (final id in visits[i].partIds)
                                            _PartChip(
                                              partId: id,
                                              name:
                                                  controller.catalog
                                                      .part(id)
                                                      ?.nameFa ??
                                                  id,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'حذف',
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: BrandColors.muted,
                                  ),
                                  onPressed: () => _confirmDelete(context, () {
                                    controller.deleteVisit(visits[i].id);
                                  }),
                                ),
                              ],
                            ),
                          ),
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

  static Future<void> _confirmDelete(
    BuildContext context,
    VoidCallback onConfirm,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('این سرویس پاک بشه؟'),
        content: const Text('یادآورها بدون این سرویس دوباره حساب می‌شن.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('نه'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: BrandColors.danger),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok ?? false) onConfirm();
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Surface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.bodySmall?.copyWith(color: BrandColors.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _PartChip extends StatelessWidget {
  const _PartChip({required this.partId, required this.name});

  final String partId;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: BrandColors.violetLight,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(partIcon(partId), size: 16, color: BrandColors.violet),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: BrandColors.violetDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
