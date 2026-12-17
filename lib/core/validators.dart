// Pure input-validation helpers used by auth forms.
//
// All error messages are in Indonesian (id_ID).
// Each function returns `null` when the input is valid,
// or an error-message [String] when invalid.

/// Validates an email address.
///
/// Rules:
/// - Must not be empty/null.
/// - Must contain `@` followed by at least one `.` in the domain part.
String? validateEmail(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Email tidak boleh kosong';
  }

  // Simple regex: local@domain with at least one dot after @.
  final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
  if (!emailRegex.hasMatch(value.trim())) {
    return 'Periksa penulisan email, misalnya nama@email.com.';
  }

  return null;
}

/// Validates a password.
///
/// Rules:
/// - Must not be empty/null.
/// - Must be at least 6 characters long.
String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'Kata sandi tidak boleh kosong';
  }

  if (value.length < 6) {
    return 'Kata sandi minimal 6 karakter';
  }

  return null;
}

/// Validates that a confirmation password matches the original [password].
///
/// Rules:
/// - Must not be empty/null.
/// - Must be identical to [password].
String? validateConfirmPassword(String? value, String password) {
  if (value == null || value.isEmpty) {
    return 'Konfirmasi kata sandi tidak boleh kosong';
  }

  if (value != password) {
    return 'Kata sandi tidak cocok';
  }

  return null;
}

/// Validates odometer reading input according to docs/SPEC.md (F4 & 2.1).
///
/// Rules:
/// - Must not be empty/null.
/// - Must be a valid non-negative integer.
/// - New KM must not be lower than [currentKm].
String? validateOdometerInput(String? value, int currentKm) {
  if (value == null || value.trim().isEmpty) {
    return 'Kilometer tidak boleh kosong';
  }

  final cleaned = value.trim().replaceAll('.', '').replaceAll(',', '');
  final parsed = int.tryParse(cleaned);

  if (parsed == null) {
    return 'Kilometer harus berupa angka yang valid';
  }

  if (parsed < 0) {
    return 'Angka KM tidak boleh kurang dari 0.';
  }

  if (parsed < currentKm) {
    return 'Angka KM baru tidak boleh lebih kecil dari catatan terakhir ($currentKm KM).';
  }

  return null;
}

/// Validates a display name for the profile page (F9).
///
/// Rules:
/// - Must not be empty after trimming.
/// - Length 2 to 40 characters.
String? validateDisplayName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Nama tidak boleh kosong';
  if (name.length < 2) return 'Nama minimal 2 karakter';
  if (name.length > 40) return 'Nama maksimal 40 karakter';
  return null;
}

/// Validates a new password when changing it (F9).
///
/// Rules: same as [validatePassword], and must differ from [currentPassword].
String? validateNewPassword(String? value, String currentPassword) {
  final basic = validatePassword(value);
  if (basic != null) return basic;
  if (value == currentPassword) {
    return 'Kata sandi baru harus berbeda dari kata sandi lama';
  }
  return null;
}

/// Default display name taken from the part of [email] before `@`.
String defaultDisplayName(String? email) {
  final local = (email ?? '').split('@').first.trim();
  if (local.isEmpty) return 'Pengguna MotoCare';
  return local.length > 40 ? local.substring(0, 40) : local;
}
