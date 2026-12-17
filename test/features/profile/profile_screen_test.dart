import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/features/admin/viewmodels/admin_providers.dart';
import 'package:motocare/features/admin/views/admin_users_screen.dart';
import 'package:motocare/features/auth/viewmodels/auth_providers.dart';
import 'package:motocare/features/chatbot/viewmodels/api_key_providers.dart';
import 'package:motocare/features/profile/models/user_profile_model.dart';
import 'package:motocare/features/profile/viewmodels/profile_providers.dart';
import 'package:motocare/features/profile/views/profile_screen.dart';

import '../chatbot/api_key_providers_test.dart' show FakeApiKeyStore;

const _me = UserProfile(uid: 'u1', email: 'budi@uji.test', displayName: 'Budi');

Widget _app(Widget screen, {required bool isAdmin, List<UserProfile>? users}) {
  return ProviderScope(
    overrides: [
      apiKeyStoreProvider.overrideWithValue(FakeApiKeyStore()),
      currentProfileProvider.overrideWith((ref) => Stream.value(_me)),
      isAdminProvider.overrideWith((ref) => Stream.value(isAdmin)),
      authStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
      if (users != null)
        adminUsersProvider.overrideWith((ref) => Stream.value(users)),
    ],
    child: MaterialApp(home: screen),
  );
}

void main() {
  group('ProfileScreen (F9)', () {
    testWidgets(
      'pengguna biasa: lencana Pengguna, bisa hapus akun, tanpa Panel Admin',
      (tester) async {
        await tester.pumpWidget(_app(const ProfileScreen(), isAdmin: false));
        await tester.pumpAndSettle();

        expect(find.text('Profil & Pengaturan'), findsOneWidget);
        expect(find.text('Pengguna'), findsOneWidget);
        expect(find.text('Budi'), findsWidgets);
        expect(find.text('PANEL ADMIN'), findsNothing);
        expect(find.text('Kelola Pengguna'), findsNothing);
        await tester.scrollUntilVisible(find.text('Hapus akun saya'), 200);
        expect(find.text('Hapus akun saya'), findsOneWidget);
      },
    );

    testWidgets(
      'admin: judul dan lencana Admin, ada Panel Admin, tanpa hapus akun',
      (tester) async {
        await tester.pumpWidget(_app(const ProfileScreen(), isAdmin: true));
        await tester.pumpAndSettle();

        expect(find.text('Profil & Pengaturan Admin'), findsOneWidget);
        expect(find.text('Admin'), findsOneWidget);
        expect(find.text('PANEL ADMIN'), findsOneWidget);
        expect(find.text('Kelola Pengguna'), findsOneWidget);
        expect(find.text('Hapus akun saya'), findsNothing);
      },
    );

    testWidgets('ganti kata sandi menolak kata sandi baru yang sama', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const ProfileScreen(), isAdmin: false));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ganti kata sandi'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(EditableText),
      );
      await tester.enterText(fields.at(0), 'rahasia123');
      await tester.enterText(fields.at(1), 'rahasia123');
      await tester.enterText(fields.at(2), 'rahasia123');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Simpan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Kata sandi baru harus berbeda dari kata sandi lama'),
        findsOneWidget,
      );
    });
  });

  group('AdminUsersScreen (F10)', () {
    testWidgets('bukan admin tidak bisa melihat daftar pengguna', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const AdminUsersScreen(), isAdmin: false));
      await tester.pumpAndSettle();

      expect(find.text('Halaman ini khusus admin.'), findsOneWidget);
      expect(find.text('Total akun'), findsNothing);
    });

    testWidgets('admin melihat daftar, status dengan teks, dan bisa mencari', (
      tester,
    ) async {
      const users = [
        UserProfile(uid: 'a', email: 'ani@uji.test', displayName: 'Ani'),
        UserProfile(
          uid: 'b',
          email: 'beni@uji.test',
          displayName: 'Beni',
          disabled: true,
        ),
      ];
      await tester.pumpWidget(
        _app(const AdminUsersScreen(), isAdmin: true, users: users),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ani'), findsOneWidget);
      expect(find.text('Beni'), findsOneWidget);
      // Tombol mengikuti status: akun aktif -> Nonaktifkan, nonaktif -> Aktifkan.
      expect(
        find.widgetWithText(OutlinedButton, 'Nonaktifkan'),
        findsOneWidget,
      );
      expect(find.widgetWithText(OutlinedButton, 'Aktifkan'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'beni');
      await tester.pumpAndSettle();
      expect(find.text('Ani'), findsNothing);
      expect(find.text('Beni'), findsOneWidget);
    });
  });
}
