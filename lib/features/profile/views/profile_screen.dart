import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_shapes.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/app_card.dart';
import '../../chatbot/viewmodels/api_key_providers.dart';
import '../../chatbot/views/widgets/api_key_dialog.dart';
import '../models/user_profile_model.dart';
import '../repositories/profile_repository.dart';
import '../viewmodels/profile_providers.dart';
import 'widgets/profile_dialogs.dart';

/// Halaman Profil & Pengaturan (F9). Tampilan admin berbeda: lencana Admin,
/// bagian Panel Admin, dan tanpa tombol hapus akun.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final isAdmin = ref.watch(isAdminProvider).asData?.value ?? false;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Text(
          isAdmin ? 'Profil & Pengaturan Admin' : 'Profil & Pengaturan',
          style: AppTypography.headlineSm(),
        ),
      ),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              'Profil belum bisa dimuat. Periksa koneksi internet, lalu coba lagi.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
            ),
          ),
        ),
        data: (profile) => profile == null
            ? const SizedBox.shrink()
            : _ProfileBody(profile: profile, isAdmin: isAdmin),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.profile, required this.isAdmin});

  final UserProfile profile;
  final bool isAdmin;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
    String success,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(success)));
    } on ProfileException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Data tetap tersimpan di akun Anda. Masuk lagi kapan saja.',
        ),
        actions: [
          TextButton(
            onPressed: () => ctx.pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => ctx.pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(profileViewModelProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasApiKey = ref.watch(apiKeyProvider).isReady;
    final vm = ref.read(profileViewModelProvider);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _ProfileHeader(profile: profile, isAdmin: isAdmin),
        if (isAdmin) ...[
          const SizedBox(height: AppSpacing.lg),
          const _SectionTitle('Panel Admin'),
          _AdminPanelCard(onOpen: () => context.push('/admin')),
        ],
        const SizedBox(height: AppSpacing.lg),
        const _SectionTitle('Akun'),
        _TileCard(
          child: Column(
            children: [
              _SettingTile(
                icon: Symbols.badge,
                title: 'Ubah nama',
                subtitle: profile.displayName,
                onTap: () => EditNameDialog.show(context, profile.displayName),
              ),
              const Divider(height: 1),
              _SettingTile(
                icon: Symbols.mail,
                title: 'Email',
                subtitle: profile.email,
              ),
              const Divider(height: 1),
              _SettingTile(
                icon: Symbols.lock_reset,
                title: 'Ganti kata sandi',
                subtitle: 'Wajib isi kata sandi saat ini',
                onTap: () => ChangePasswordDialog.show(context),
              ),
              const Divider(height: 1),
              _SettingTile(
                icon: Symbols.forward_to_inbox,
                title: 'Kirim email reset kata sandi',
                subtitle: 'Tautan dikirim ke ${profile.email}',
                onTap: () => _run(
                  context,
                  vm.sendPasswordReset,
                  'Email reset terkirim. Cek kotak masuk atau folder spam.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const _SectionTitle('Pengaturan'),
        _TileCard(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(
                  Symbols.notifications,
                  color: AppColors.primary,
                ),
                title: Text('Pengingat servis', style: AppTypography.bodyMd()),
                subtitle: Text(
                  profile.notificationsEnabled
                      ? 'Aktif: diberi tahu sebelum komponen habis'
                      : 'Mati: tidak ada notifikasi jadwal servis',
                  style: AppTypography.bodySm(),
                ),
                value: profile.notificationsEnabled,
                onChanged: (value) => _run(
                  context,
                  () => vm.setNotificationsEnabled(value),
                  value
                      ? 'Pengingat servis dinyalakan.'
                      : 'Pengingat servis dimatikan.',
                ),
              ),
              const Divider(height: 1),
              _SettingTile(
                icon: Symbols.key,
                title: 'Kode akses AI (Groq)',
                subtitle: hasApiKey ? 'Tersimpan di HP ini' : 'Belum diatur',
                onTap: () => ApiKeyDialog.show(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _TileCard(
          child: Column(
            children: [
              _SettingTile(
                icon: Symbols.logout,
                title: 'Keluar dari akun',
                onTap: () => _confirmSignOut(context, ref),
              ),
              if (!isAdmin) ...[
                const Divider(height: 1),
                _SettingTile(
                  icon: Symbols.person_remove,
                  title: 'Hapus akun saya',
                  subtitle: 'Semua motor dan riwayat ikut terhapus',
                  destructive: true,
                  onTap: () => DeleteAccountDialog.show(context),
                ),
              ],
            ],
          ),
        ),
        if (isAdmin) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Akun admin tidak bisa dihapus dari aplikasi. Cabut status admin lewat Firebase Console terlebih dahulu.',
            style: AppTypography.bodySm(),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile, required this.isAdmin});

  final UserProfile profile;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final accent = isAdmin ? AppColors.onPrimaryFixed : AppColors.primary;
    return AppCard(
      backgroundColor: isAdmin
          ? AppColors.primaryFixed
          : AppColors.surfaceContainerLowest,
      borderColor: isAdmin ? AppColors.primaryFixedDim : AppColors.borderSlate,
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: isAdmin
                ? AppColors.primary
                : AppColors.primaryFixed,
            child: Text(
              profile.initial,
              style: AppTypography.headlineMd(
                color: isAdmin ? AppColors.onPrimary : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  style: AppTypography.headlineSm(color: accent),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(profile.email, style: AppTypography.bodySm()),
                const SizedBox(height: AppSpacing.sm),
                _RoleChip(isAdmin: isAdmin),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lencana peran: teks + ikon, tidak hanya warna.
class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final fg = isAdmin
        ? AppColors.onPrimary
        : AppColors.onSecondaryFixedVariant;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: isAdmin ? AppColors.primary : AppColors.secondaryFixed,
        borderRadius: AppShapes.roundedFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isAdmin ? Symbols.shield_person : Symbols.person,
            size: 16,
            color: fg,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            isAdmin ? 'Admin' : 'Pengguna',
            style: AppTypography.labelMd(color: fg),
          ),
        ],
      ),
    );
  }
}

class _AdminPanelCard extends StatelessWidget {
  const _AdminPanelCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppColors.inverseSurface,
      borderColor: null,
      onTap: onOpen,
      child: Row(
        children: [
          const Icon(
            Symbols.manage_accounts,
            color: AppColors.inversePrimary,
            size: 32,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kelola Pengguna',
                  style: AppTypography.headlineSm(
                    color: AppColors.inverseOnSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Lihat semua akun, nonaktifkan atau aktifkan kembali.',
                  style: AppTypography.bodySm(
                    color: AppColors.inverseOnSurface,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Symbols.chevron_right, color: AppColors.inverseOnSurface),
        ],
      ),
    );
  }
}

/// Kartu berisi daftar ListTile. Material transparan di dalam kartu supaya
/// efek sentuh (ripple) tetap terlihat di atas latar kartu.
class _TileCard extends StatelessWidget {
  const _TileCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: AppShapes.roundedDefault,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
    child: Text(text.toUpperCase(), style: AppTypography.labelCaps()),
  );
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.error : AppColors.onSurface;
    return ListTile(
      minTileHeight: 56,
      leading: Icon(
        icon,
        color: destructive ? AppColors.error : AppColors.primary,
      ),
      title: Text(title, style: AppTypography.bodyMd(color: color)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: AppTypography.bodySm()),
      trailing: onTap == null ? null : const Icon(Symbols.chevron_right),
      onTap: onTap,
    );
  }
}
