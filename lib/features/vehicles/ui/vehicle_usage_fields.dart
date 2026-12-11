import 'package:flutter/material.dart';

import '../../../core/vehicle_usage.dart';
import '../../../core/odometer_calculator.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_shapes.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/app_text_field.dart';

class VehicleUsageFields extends StatelessWidget {
  const VehicleUsageFields({
    super.key,
    required this.purpose,
    required this.period,
    required this.distanceController,
    required this.distanceError,
    required this.onPurposeChanged,
    required this.onPeriodChanged,
    required this.onDistanceChanged,
  });

  final RidingPurpose? purpose;
  final DistancePeriod period;
  final TextEditingController distanceController;
  final String? distanceError;
  final ValueChanged<RidingPurpose?> onPurposeChanged;
  final ValueChanged<DistancePeriod> onPeriodChanged;
  final ValueChanged<String> onDistanceChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Motor biasanya dipakai untuk apa?',
          style: AppTypography.labelMd(),
        ),
        const SizedBox(height: AppSpacing.sm),
        RadioGroup<RidingPurpose>(
          groupValue: purpose,
          onChanged: onPurposeChanged,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final option in RidingPurpose.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: RadioListTile<RidingPurpose>(
                      value: option,
                      toggleable: true,
                      selected: option == purpose,
                      selectedTileColor: AppColors.primaryFixed.withValues(
                        alpha: 0.25,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppShapes.roundedDefault,
                        side: BorderSide(
                          color: option == purpose
                              ? AppColors.primary
                              : AppColors.outlineVariant,
                        ),
                      ),
                      title: Text(option.label, style: AppTypography.bodyMd()),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Perkiraan jarak tempuh (opsional)',
          style: AppTypography.labelMd(),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final option in DistancePeriod.values)
              ChoiceChip(
                label: Text(option.label),
                selected: option == period,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => onPeriodChanged(option),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        AppTextField(
          controller: distanceController,
          keyboardType: TextInputType.number,
          hintText: period == DistancePeriod.month
              ? 'Contoh: 600'
              : 'Contoh: 20',
          suffix: Text(period == DistancePeriod.month ? 'km/bulan' : 'km/hari'),
          helperText: 'Dipakai untuk memperkirakan tanggal servis sampai catatan KM motor mencukupi.',
          errorText: distanceError,
          onChanged: onDistanceChanged,
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: distanceController,
          builder: (context, value, _) {
            final km = int.tryParse(value.text.trim());
            final daily = VehicleUsage(
              distanceKm: km,
              period: period,
            ).estimatedDailyKm;
            if (daily == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                formatDailyAverageKm(daily),
                style: AppTypography.labelMd(color: AppColors.primary),
              ),
            );
          },
        ),
      ],
    );
  }
}
