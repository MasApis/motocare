import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/core/validators.dart';

void main() {
  group('validateEmail', () {
    test('mengembalikan error jika null', () {
      expect(validateEmail(null), 'Email tidak boleh kosong');
    });

    test('mengembalikan error jika string kosong', () {
      expect(validateEmail(''), 'Email tidak boleh kosong');
    });

    test('mengembalikan error jika hanya spasi', () {
      expect(validateEmail('   '), 'Email tidak boleh kosong');
    });

    test('mengembalikan error jika tidak ada @', () {
      expect(validateEmail('namaemail.com'), 'Periksa penulisan email, misalnya nama@email.com.');
    });

    test('mengembalikan error jika tidak ada titik setelah @', () {
      expect(validateEmail('nama@emailcom'), 'Periksa penulisan email, misalnya nama@email.com.');
    });

    test('mengembalikan error jika tidak ada domain setelah @', () {
      expect(validateEmail('nama@'), 'Periksa penulisan email, misalnya nama@email.com.');
    });

    test('mengembalikan null (valid) untuk email normal', () {
      expect(validateEmail('user@example.com'), isNull);
    });

    test('mengembalikan null (valid) untuk email dengan subdomain', () {
      expect(validateEmail('user@mail.example.co.id'), isNull);
    });

    test('mengembalikan null (valid) untuk email dengan spasi di sekitarnya', () {
      expect(validateEmail(' user@example.com '), isNull);
    });
  });

  group('validatePassword', () {
    test('mengembalikan error jika null', () {
      expect(validatePassword(null), 'Kata sandi tidak boleh kosong');
    });

    test('mengembalikan error jika string kosong', () {
      expect(validatePassword(''), 'Kata sandi tidak boleh kosong');
    });

    test('mengembalikan error jika kurang dari 6 karakter', () {
      expect(validatePassword('abc'), 'Kata sandi minimal 6 karakter');
    });

    test('mengembalikan error jika tepat 5 karakter', () {
      expect(validatePassword('12345'), 'Kata sandi minimal 6 karakter');
    });

    test('mengembalikan null (valid) jika tepat 6 karakter', () {
      expect(validatePassword('123456'), isNull);
    });

    test('mengembalikan null (valid) jika lebih dari 6 karakter', () {
      expect(validatePassword('sandiaman123'), isNull);
    });
  });

  group('validateConfirmPassword', () {
    test('mengembalikan error jika null', () {
      expect(
        validateConfirmPassword(null, 'password'),
        'Konfirmasi kata sandi tidak boleh kosong',
      );
    });

    test('mengembalikan error jika string kosong', () {
      expect(
        validateConfirmPassword('', 'password'),
        'Konfirmasi kata sandi tidak boleh kosong',
      );
    });

    test('mengembalikan error jika tidak cocok', () {
      expect(
        validateConfirmPassword('passwordlain', 'password'),
        'Kata sandi tidak cocok',
      );
    });

    test('mengembalikan null (valid) jika cocok', () {
      expect(
        validateConfirmPassword('password123', 'password123'),
        isNull,
      );
    });

    test('mengembalikan error jika berbeda huruf besar/kecil', () {
      expect(
        validateConfirmPassword('Password', 'password'),
        'Kata sandi tidak cocok',
      );
    });
  });

  group('validateOdometerInput', () {
    test('mengembalikan error jika null', () {
      expect(validateOdometerInput(null, 10000), 'Kilometer tidak boleh kosong');
    });

    test('mengembalikan error jika kosong atau hanya spasi', () {
      expect(validateOdometerInput('', 10000), 'Kilometer tidak boleh kosong');
      expect(validateOdometerInput('   ', 10000), 'Kilometer tidak boleh kosong');
    });

    test('mengembalikan error jika bukan angka', () {
      expect(validateOdometerInput('abc', 10000), 'Kilometer harus berupa angka yang valid');
      expect(validateOdometerInput('12a34', 10000), 'Kilometer harus berupa angka yang valid');
      expect(validateOdometerInput('12.34.ab', 10000), 'Kilometer harus berupa angka yang valid');
    });

    test('mengembalikan error jika negatif', () {
      expect(validateOdometerInput('-500', 0), 'Angka KM tidak boleh kurang dari 0.');
    });

    test('mengembalikan error jika KM baru lebih kecil dari KM saat ini (KM tidak boleh turun)', () {
      expect(
        validateOdometerInput('9999', 10000),
        'Angka KM baru tidak boleh lebih kecil dari catatan terakhir (10000 KM).',
      );
      expect(
        validateOdometerInput('5000', 14280),
        'Angka KM baru tidak boleh lebih kecil dari catatan terakhir (14280 KM).',
      );
    });

    test('mengembalikan null (valid) jika KM baru sama dengan KM saat ini', () {
      expect(validateOdometerInput('10000', 10000), isNull);
    });

    test('mengembalikan null (valid) jika KM baru lebih besar dari KM saat ini', () {
      expect(validateOdometerInput('10500', 10000), isNull);
    });

    test('mengembalikan null (valid) jika menggunakan titik pemisah ribuan', () {
      expect(validateOdometerInput('10.500', 10000), isNull);
      expect(validateOdometerInput('15.000', 14280), isNull);
    });
  });

  group('validateDisplayName', () {
    test('kosong atau spasi ditolak', () {
      expect(validateDisplayName(null), 'Nama tidak boleh kosong');
      expect(validateDisplayName('   '), 'Nama tidak boleh kosong');
    });
    test('kurang dari 2 karakter ditolak', () {
      expect(validateDisplayName('A'), 'Nama minimal 2 karakter');
    });
    test('lebih dari 40 karakter ditolak', () {
      expect(validateDisplayName('a' * 41), 'Nama maksimal 40 karakter');
    });
    test('nama wajar diterima (spasi di tepi diabaikan)', () {
      expect(validateDisplayName('  Akbar  '), isNull);
      expect(validateDisplayName('a' * 40), isNull);
    });
  });

  group('validateNewPassword', () {
    test('mengikuti aturan kata sandi biasa', () {
      expect(validateNewPassword('', 'lama123'), 'Kata sandi tidak boleh kosong');
      expect(validateNewPassword('12345', 'lama123'), 'Kata sandi minimal 6 karakter');
    });
    test('tidak boleh sama dengan kata sandi lama', () {
      expect(
        validateNewPassword('lama123', 'lama123'),
        'Kata sandi baru harus berbeda dari kata sandi lama',
      );
    });
    test('kata sandi baru yang berbeda diterima', () {
      expect(validateNewPassword('baru456', 'lama123'), isNull);
    });
  });

  group('defaultDisplayName', () {
    test('memakai bagian email sebelum @', () {
      expect(defaultDisplayName('akbar.motor@gmail.com'), 'akbar.motor');
    });
    test('email kosong memakai nama umum', () {
      expect(defaultDisplayName(null), 'Pengguna MotoCare');
      expect(defaultDisplayName(''), 'Pengguna MotoCare');
    });
  });
}
