import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_shapes.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_status_badge.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../auth/viewmodels/auth_providers.dart';
import '../../profile/models/user_profile_model.dart';
import '../../profile/repositories/profile_repository.dart';
import '../../profile/viewmodels/profile_providers.dart';
import '../viewmodels/admin_providers.dart';

/// Halaman Kelola Pengguna khusus admin (F10).
class AdminUsersScreen extends ConsumerWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdminAsync = ref.watch(isAdminProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Text('Kelola Pengguna', style: AppTypography.headlineSm()),
      ),
      body: isAdminAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const _Message(
          icon: Symbols.cloud_off,
          text: 'Status admin belum bisa diperiksa. Periksa koneksi internet.',
        ),
        data: (isAdmin) => isAdmin
            ? const _AdminUsersBody()
            : const _Message(
                icon: Symbols.lock,
                text: 'Halaman ini khusus admin.',
              ),
      ),
    );
  }
}

class _AdminUsersBody extends ConsumerWidget {
  const _AdminUsersBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(adminUsersProvider).asData?.value ?? const [];
    final filtered = ref.watch(filteredAdminUsersProvider);
    final myUid = ref.watch(authStateProvider).asData?.value?.uid;
    final disabledCount = all.where((u) => u.disabled).length;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Row(
          children: [
            Expanded(
              child: _StatTile(label: 'Total akun', value: all.length),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StatTile(
                label: 'Aktif',
                value: all.length - disabledCount,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StatTile(label: 'Nonaktif', value: disabledCount),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          hintText: 'Cari nama atau email',
          prefixIcon: const Icon(Symbols.search),
          onChanged: ref.read(adminSearchProvider.notifier).set,
        ),
        const SizedBox(height: AppSpacing.md),
        ...filtered.when(
          loading: () => [const Center(child: CircularProgressIndicator())],
          error: (_, _) => [
            const _Message(
              icon: Symbols.error,
              text: 'Daftar pengguna belum bisa dimuat. Pastikan Firestore rules terbaru sudah dipasang.',
            ),
          ],
          data: (users) => users.isEmpty
              ? [
                  const _Message(
                    icon: Symbols.person_search,
                    text: 'Tidak ada pengguna yang cocok.',
                  ),
                ]
              : [
                  for (final user in users) ...[
                    _UserCard(user: user, isSelf: user.uid == myUid),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Pengguna muncul di daftar setelah membuka aplikasi versi ini minimal sekali. Akun nonaktif tidak bisa membuka data motornya sampai diaktifkan kembali.',
          style: AppTypography.bodySm(),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.sm),
    child: Column(
      children: [
        Text(
          '$value',
          style: AppTypography.headlineMd(color: AppColors.primary),
        ),
        Text(label, style: AppTypography.bodySm(), textAlign: TextAlign.center),
      ],
    ),
  );
}

class _UserCard extends ConsumerStatefulWidget {
  const _UserCard({required this.user, required this.isSelf});

  final UserProfile user;
  final bool isSelf;

  @override
  ConsumerState<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends ConsumerState<_UserCard> {
  bool _busy = false;

  Future<void> _toggle() async {
    final user = widget.user;
    final disable = !user.disabled;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(disable ? 'Nonaktifkan akun?' : 'Aktifkan kembali akun?'),
        content: Text(
          disable
              ? '${user.displayName} (${user.email}) tidak akan bisa membuka data motornya sampai diaktifkan kembali. Data tidak dihapus.'
              : '${user.displayName} (${user.email}) bisa memakai aplikasi lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              disable ? 'Nonaktifkan' : 'Aktifkan',
              style: TextStyle(
                color: disable ? AppColors.error : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(adminRepositoryProvider)
          .setUserDisabled(user.uid, disable);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            disable ? 'Akun dinonaktifkan.' : 'Akun diaktifkan kembali.',
          ),
        ),
      );
    } on ProfileException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final created = user.createdAt == null
        ? null
        : DateFormat('d MMM yyyy', 'id_ID').format(user.createdAt!);
    return AppCard(
      backgroundColor: user.disabled
          ? AppColors.statusCriticalBg
          : AppColors.surfaceContainerLowest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primaryFixed,
                child: Text(
                  user.initial,
                  style: AppTypography.labelMd(color: AppColors.primary),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isSelf
                          ? '${user.displayName} (Anda)'
                          : user.displayName,
                      style: AppTypography.bodyMd(),
                    ),
                    Text(user.email, style: AppTypography.bodySm()),
                    if (created != null)
                      Text('Terdaftar $created', style: AppTypography.bodySm()),
                  ],
                ),
              ),
              user.disabled
                  ? AppStatusBadge.critical(label: 'Nonaktif')
                  : AppStatusBadge.safe(label: 'Aktif'),
            ],
          ),
          if (!widget.isSelf) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _toggle,
                  icon: Icon(
                    user.disabled ? Symbols.person_check : Symbols.block,
                    size: 18,
                  ),
                  label: Text(user.disabled ? 'Aktifkan' : 'Nonaktifkan'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: user.disabled
                        ? AppColors.primary
                        : AppColors.error,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppShapes.roundedFull,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 40, color: AppColors.outline),
        const SizedBox(height: AppSpacing.sm),
        Text(
          text,
          textAlign: TextAlign.center,
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
      ],
    ),
  );
}
