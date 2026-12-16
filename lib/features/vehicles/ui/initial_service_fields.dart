import 'package:flutter/material.dart';

import '../../../core/vehicle_components.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';

class InitialServiceFields extends StatelessWidget {
  const InitialServiceFields({
    super.key,
    required this.type,
    required this.known,
    required this.onKnownChanged,
    required this.kmController,
    required this.intervalController,
    this.kmError,
    this.intervalError,
  });

  final String type;
  final bool known;
  final ValueChanged<bool> onKnownChanged;
  final TextEditingController kmController;
  final TextEditingController intervalController;
  final String? kmError;
  final String? intervalError;

  @override
  Widget build(BuildContext context) {
    final name = ComponentType.getLabel(type);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: AppTypography.headlineSm()),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Masih ingat KM saat terakhir diganti?',
            style: AppTypography.bodyMd(),
          ),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: const Text('Belum tahu'),
                selected: !known,
                onSelected: (_) => onKnownChanged(false),
              ),
              ChoiceChip(
                label: const Text('Isi KM'),
                selected: known,
                onSelected: (_) => onKnownChanged(true),
              ),
            ],
          ),
          if (known) ...[
            const SizedBox(height: AppSpacing.xs),
            AppTextField(
              key: ValueKey('baseline-$type'),
              label: 'KM saat $name diganti',
              controller: kmController,
              keyboardType: TextInputType.number,
              errorText: kmError,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Jarak antar penggantian (km)',
            controller: intervalController,
            keyboardType: TextInputType.number,
            errorText: intervalError,
          ),
        ],
      ),
    );
  }
}
