import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/app_button.dart';
import '../viewmodels/profile_providers.dart';

/// Ditampilkan saat admin menonaktifkan akun ini (F10).
class DisabledAccountScreen extends ConsumerWidget {
  const DisabledAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Symbols.block, size: 64, color: AppColors.error),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Akun dinonaktifkan',
                style: AppTypography.headlineMd(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Admin MotoCare menonaktifkan akun ini. Data motor Anda tidak dihapus dan bisa dibuka lagi setelah akun diaktifkan kembali.',
                style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                text: 'Keluar',
                icon: const Icon(Symbols.logout),
                onPressed: () => ref.read(profileViewModelProvider).signOut(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
