import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/core/vehicle_components.dart';

void main() {
  group('createDefaultComponents', () {
    test('membuat tepat tiga komponen dengan tipe yang benar', () {
      final components = createDefaultComponents(5000);

      expect(components.length, 3);
      expect(components[0].type, ComponentType.engineOil);
      expect(components[1].type, ComponentType.gearOil);
      expect(components[2].type, ComponentType.vBelt);
    });

    test('menggunakan interval default sesuai SPEC bagian 2.1', () {
      final components = createDefaultComponents(10000);

      final engineOil = components.firstWhere((c) => c.type == ComponentType.engineOil);
      final gearOil = components.firstWhere((c) => c.type == ComponentType.gearOil);
      final vBelt = components.firstWhere((c) => c.type == ComponentType.vBelt);

      expect(engineOil.intervalKm, 2000);
      expect(gearOil.intervalKm, 8000);
      expect(vBelt.intervalKm, 20000);
    });

    test('riwayat kosong tetap belum diketahui saat motor dibuat', () {
      const currentKm = 14280;
      final components = createDefaultComponents(currentKm);

      for (final component in components) {
        expect(component.lastServiceKm, isNull);
        expect(component.baselineKm, isNull);
      }
    });

    test('menyimpan KM penggantian per komponen dan menolak nilai di luar rentang', () {
      final components = createDefaultComponents(11500, initialServiceKms: {'engine_oil': 10000, 'gear_oil': 0});
      expect(components.first.lastServiceKm, 10000);
      expect(components[1].baselineKm, 0);
      expect(components.last.baselineKm, isNull);
      for (final km in [-1, 11501]) {
        expect(() => createDefaultComponents(11500, initialServiceKms: {'engine_oil': km}), throwsArgumentError);
      }
    });
  });

  group('ComponentType & Labels', () {
    test('memberikan label bahasa Indonesia yang ramah', () {
      expect(ComponentType.getLabel(ComponentType.engineOil), 'Oli Mesin');
      expect(ComponentType.getLabel(ComponentType.gearOil), 'Oli Gardan');
      expect(ComponentType.getLabel(ComponentType.vBelt), 'V-Belt');
      expect(ComponentType.getLabel('unknown'), 'unknown');
    });
  });

  group('DefaultIntervals', () {
    test('forType mengembalikan interval default yang sesuai', () {
      expect(DefaultIntervals.forType(ComponentType.engineOil), 2000);
      expect(DefaultIntervals.forType(ComponentType.gearOil), 8000);
      expect(DefaultIntervals.forType(ComponentType.vBelt), 20000);
      expect(DefaultIntervals.forType('other'), 2000);
    });
  });

  group('DefaultComponentData', () {
    test('toMap dan label bekerja dengan benar', () {
      const data = DefaultComponentData(
        type: ComponentType.engineOil,
        intervalKm: 2000,
        lastServiceKm: 5000,
        baselineKm: 5000,
      );

      expect(data.label, 'Oli Mesin');
      final map = data.toMap();
      expect(map['type'], ComponentType.engineOil);
      expect(map['intervalKm'], 2000);
      expect(map['lastServiceKm'], 5000);
      expect(map['baselineKm'], 5000);
    });
  });

  group('VehiclePresets', () {
    test('memiliki daftar preset matic populer', () {
      expect(VehiclePresets.brands, containsAll(['Honda', 'Yamaha', 'Suzuki', 'Vespa']));
      expect(VehiclePresets.models, isNotEmpty);
      expect(VehiclePresets.models.any((m) => m.brand == 'Honda' && m.model == 'Vario 160'), isTrue);
      final preset = VehiclePresets.models.first;
      expect(preset.fullName, '${preset.brand} ${preset.model}');
    });
  });
}
