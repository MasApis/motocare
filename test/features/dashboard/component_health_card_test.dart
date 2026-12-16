import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:motocare/core/vehicle_components.dart';
import 'package:motocare/features/dashboard/views/widgets/component_health_card.dart';
import 'package:motocare/shared/widgets/app_progress_bar.dart';

void main() {
  Widget buildTestableWidget(Widget child) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: child,
        ),
      ),
    );
  }

  group('ComponentHealthCard Widget Tests', () {
    testWidgets('riwayat belum diketahui tidak menampilkan persen atau sisa km', (tester) async {
      await tester.pumpWidget(buildTestableWidget(const ComponentHealthCard(
        componentType: ComponentType.gearOil, intervalKm: 8000, lastServiceKm: null, currentKm: 11500,
      )));
      expect(find.text('Riwayat awal belum diketahui'), findsOneWidget);
      expect(find.byType(AppProgressBar), findsNothing);
      expect(find.textContaining('%'), findsNothing);
    });
    testWidgets('menampilkan tanggal perkiraan dalam bahasa Indonesia', (tester) async {
      await initializeDateFormatting('id_ID', null);
      await tester.pumpWidget(buildTestableWidget(ComponentHealthCard(
        componentType: ComponentType.engineOil, intervalKm: 2000,
        lastServiceKm: 1000, currentKm: 1000, reminderDate: DateTime(2027, 1, 4),
      )));
      expect(find.text('Perkiraan mencapai sisa 10% pada 4 Januari 2027.'), findsOneWidget);
    });
    testWidgets('menampilkan perkiraan jadwal ganti Oli Mesin (> 30%) dengan benar', (tester) async {
      // Oli mesin: interval 2000, lastServiceKm 10000, currentKm 10500 (terpakai 500 km = 25%, sisa 1500 km = 75%)
      await tester.pumpWidget(
        buildTestableWidget(
          const ComponentHealthCard(
            componentType: ComponentType.engineOil,
            intervalKm: 2000,
            lastServiceKm: 10000,
            currentKm: 10500,
          ),
        ),
      );

      // Verifikasi judul dan interval
      expect(find.text('Oli Mesin'), findsOneWidget);
      expect(find.text('Jarak antar penggantian: 2.000 km'), findsOneWidget);

      // Verifikasi status badge teks (bukan hanya warna)
      expect(find.text('Belum perlu diganti'), findsOneWidget);

      // Verifikasi persen terpakai dan sisa KM
      expect(find.text('25% jarak menuju jadwal ganti sudah terpakai.'), findsOneWidget);
      expect(
        find.text('Perkiraan berdasarkan jarak tempuh, bukan pemeriksaan fisik komponen.'),
        findsOneWidget,
      );
      expect(find.text('Sisa 1.500 km'), findsOneWidget);

      // Verifikasi ada progress bar
      expect(find.byType(AppProgressBar), findsOneWidget);
    });

    testWidgets('menampilkan Oli Gardan yang mendekati jadwal (10% - 30%) dengan benar', (tester) async {
      // Oli gardan: interval 8000, lastServiceKm 10000, currentKm 16400 (terpakai 6400 km = 80%, sisa 1600 km = 20%)
      await tester.pumpWidget(
        buildTestableWidget(
          const ComponentHealthCard(
            componentType: ComponentType.gearOil,
            intervalKm: 8000,
            lastServiceKm: 10000,
            currentKm: 16400,
          ),
        ),
      );

      expect(find.text('Oli Gardan'), findsOneWidget);
      expect(find.text('Jarak antar penggantian: 8.000 km'), findsOneWidget);

      // Teks status mendekati jadwal
      expect(find.text('Mendekati jadwal'), findsOneWidget);
      expect(find.text('80% jarak menuju jadwal ganti sudah terpakai.'), findsOneWidget);
      expect(find.text('Sisa 1.600 km'), findsOneWidget);
    });

    testWidgets('menampilkan V-belt yang perlu segera diganti (< 10%) dengan benar', (tester) async {
      // V-belt: interval 20000, lastServiceKm 10000, currentKm 29000 (terpakai 19000 km = 95%, sisa 1000 km = 5%)
      await tester.pumpWidget(
        buildTestableWidget(
          const ComponentHealthCard(
            componentType: ComponentType.vBelt,
            intervalKm: 20000,
            lastServiceKm: 10000,
            currentKm: 29000,
          ),
        ),
      );

      expect(find.text('V-Belt'), findsOneWidget);
      expect(find.text('Jarak antar penggantian: 20.000 km'), findsOneWidget);

      // Teks status segera ganti
      expect(find.text('Segera ganti'), findsOneWidget);
      expect(find.text('95% jarak menuju jadwal ganti sudah terpakai.'), findsOneWidget);
      expect(find.text('Sisa 1.000 km'), findsOneWidget);
    });

    testWidgets('menampilkan kondisi KM melebihi interval dengan teks Lewat X km', (tester) async {
      // Interval 2000, lastServiceKm 10000, currentKm 12500 (terpakai 2500 km, lewat 500 km)
      await tester.pumpWidget(
        buildTestableWidget(
          const ComponentHealthCard(
            componentType: ComponentType.engineOil,
            intervalKm: 2000,
            lastServiceKm: 10000,
            currentKm: 12500,
          ),
        ),
      );

      expect(find.text('Lewat jadwal'), findsOneWidget);
      expect(find.text('100% jarak menuju jadwal ganti sudah terpakai.'), findsOneWidget);
      expect(find.text('Lewat 500 km'), findsOneWidget);
    });

    testWidgets('memanggil callback onTap saat kartu komponen ditekan (SPEC F5)', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        buildTestableWidget(
          ComponentHealthCard(
            componentType: ComponentType.engineOil,
            intervalKm: 2000,
            lastServiceKm: 10000,
            currentKm: 11000,
            onTap: () {
              tapped = true;
            },
          ),
        ),
      );

      await tester.tap(find.byType(ComponentHealthCard));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });
  });
}
