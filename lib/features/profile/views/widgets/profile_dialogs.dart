import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/validators.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_shapes.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../repositories/profile_repository.dart';
import '../../viewmodels/profile_providers.dart';

/// Kerangka dialog bersama agar gaya semua dialog profil seragam.
class _ProfileDialogFrame extends StatelessWidget {
  const _ProfileDialogFrame({
    required this.icon,
    required this.title,
    required this.children,
    required this.actionText,
    required this.onAction,
    this.isLoading = false,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;
  final String actionText;
  final VoidCallback onAction;
  final bool isLoading;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: AppShapes.roundedDefault,
      ),
      title: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: destructive ? AppColors.error : AppColors.primary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(title, style: AppTypography.headlineSm())),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
      actions: [
        TextButton(
          onPressed: isLoading ? null : () => Navigator.of(context).pop(),
          child: Text(
            'Batal',
            style: AppTypography.labelMd(color: AppColors.onSurfaceVariant),
          ),
        ),
        if (destructive)
          TextButton(
            onPressed: isLoading ? null : onAction,
            child: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    actionText,
                    style: AppTypography.labelMd(color: AppColors.error),
                  ),
          )
        else
          SizedBox(
            width: 120,
            height: 48,
            child: AppButton(
              text: actionText,
              height: 48,
              isLoading: isLoading,
              onPressed: onAction,
            ),
          ),
      ],
    );
  }
}

/// Kolom kata sandi dengan tombol tampil/sembunyi.
class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    required this.label,
    this.errorText,
  });

  final TextEditingController controller;
  final String label;
  final String? errorText;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: widget.controller,
      label: widget.label,
      obscureText: _obscure,
      errorText: widget.errorText,
      suffixIcon: IconButton(
        icon: Icon(
          _obscure ? Symbols.visibility : Symbols.visibility_off,
          size: 20,
        ),
        tooltip: _obscure ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
    );
  }
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Dialog ubah nama tampilan.
class EditNameDialog extends ConsumerStatefulWidget {
  const EditNameDialog({super.key, required this.currentName});

  final String currentName;

  static Future<void> show(BuildContext context, String currentName) =>
      showDialog<void>(
        context: context,
        builder: (_) => EditNameDialog(currentName: currentName),
      );

  @override
  ConsumerState<EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends ConsumerState<EditNameDialog> {
  late final _controller = TextEditingController(text: widget.currentName);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final error = validateDisplayName(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(profileViewModelProvider)
          .updateDisplayName(_controller.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      _snack(context, 'Nama berhasil diubah.');
    } on ProfileException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileDialogFrame(
      icon: Symbols.badge,
      title: 'Ubah Nama',
      actionText: 'Simpan',
      isLoading: _saving,
      onAction: _save,
      children: [
        AppTextField(
          controller: _controller,
          label: 'Nama tampilan',
          hintText: 'Mis. Akbar',
          errorText: _error,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
        ),
      ],
    );
  }
}

/// Dialog ganti kata sandi (wajib isi kata sandi lama).
class ChangePasswordDialog extends ConsumerStatefulWidget {
  const ChangePasswordDialog({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => const ChangePasswordDialog(),
  );

  @override
  ConsumerState<ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  String? _currentError;
  String? _nextError;
  String? _confirmError;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _currentError = validatePassword(_current.text) == null
          ? null
          : 'Isi kata sandi saat ini';
      _nextError = validateNewPassword(_next.text, _current.text);
      _confirmError = validateConfirmPassword(_confirm.text, _next.text);
    });
    if (_currentError != null || _nextError != null || _confirmError != null) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(profileViewModelProvider)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      _snack(context, 'Kata sandi berhasil diganti.');
    } on ProfileException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _currentError = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileDialogFrame(
      icon: Symbols.lock_reset,
      title: 'Ganti Kata Sandi',
      actionText: 'Simpan',
      isLoading: _saving,
      onAction: _save,
      children: [
        _PasswordField(
          controller: _current,
          label: 'Kata sandi saat ini',
          errorText: _currentError,
        ),
        const SizedBox(height: AppSpacing.md),
        _PasswordField(
          controller: _next,
          label: 'Kata sandi baru',
          errorText: _nextError,
        ),
        const SizedBox(height: AppSpacing.md),
        _PasswordField(
          controller: _confirm,
          label: 'Ulangi kata sandi baru',
          errorText: _confirmError,
        ),
      ],
    );
  }
}

/// Dialog hapus akun: menghapus semua motor, servis, KM, lalu akun login.
class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => const DeleteAccountDialog(),
  );

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _password = TextEditingController();
  String? _error;
  bool _deleting = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Isi kata sandi untuk konfirmasi');
      return;
    }
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await ref.read(profileViewModelProvider).deleteAccount(_password.text);
      if (mounted) Navigator.of(context).pop();
    } on ProfileException catch (e) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _error = 'Akun belum berhasil dihapus. Periksa koneksi internet, lalu coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ProfileDialogFrame(
      icon: Symbols.person_remove,
      title: 'Hapus Akun',
      actionText: 'Hapus Permanen',
      destructive: true,
      isLoading: _deleting,
      onAction: _delete,
      children: [
        Text(
          'Semua motor, catatan servis, dan riwayat KM akan dihapus permanen dan tidak bisa dikembalikan.',
          style: AppTypography.bodySm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.md),
        _PasswordField(
          controller: _password,
          label: 'Kata sandi untuk konfirmasi',
          errorText: _error,
        ),
      ],
    );
  }
}
