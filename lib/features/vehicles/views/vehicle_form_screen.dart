import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../core/save_status.dart';
import '../../../core/service_calculator.dart';
import '../../auth/viewmodels/auth_providers.dart';
import '../../../core/vehicle_components.dart';
import '../../../core/vehicle_usage.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_shapes.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../repositories/vehicle_repository.dart';
import '../services/vehicle_setup_drafts.dart';
import '../viewmodels/vehicle_providers.dart';
import 'vehicle_usage_fields.dart';
import 'initial_service_fields.dart';

/// Layar Tambah / Ubah Motor
/// Mengacu pada docs/design/setup_pertama_kali_motor_motosense/
/// dengan field yang difilter sesuai docs/design/SCREENS.md
class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key, this.vehicleId, this.firstMotorUid});

  /// Jika null, layar berada dalam mode Tambah Motor.
  /// Jika terisi, layar berada dalam mode Ubah Data Motor.
  final String? vehicleId;
  final String? firstMotorUid;
  bool get firstMotor => firstMotorUid != null;

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  String _selectedBrand = VehiclePresets.brands.first;
  bool _isManualModel = false;
  String _selectedPresetModel = '';

  final _modelController = TextEditingController();
  final _nameController = TextEditingController();
  final _plateController = TextEditingController();
  final _kmController = TextEditingController();
  final _distanceController = TextEditingController();
  RidingPurpose? _purpose;
  DistancePeriod _period = DistancePeriod.day;
  int? _originalKm;
  String? _distanceError;
  bool _loadFailed = false;
  bool _careStep = false;
  final _known = <String>{};
  final _originalBaselines = <String, int?>{};
  final _baselineErrors = <String, String>{};
  final _baselineControllers = {
    for (final type in ComponentType.values) type: TextEditingController(),
  };
  VehicleSetupDrafts? _drafts;
  Timer? _draftTimer;
  AppLifecycleListener? _lifecycle;
  bool _draftReady = false;

  // Controller interval per komponen
  final _engineOilIntervalController = TextEditingController(
    text: DefaultIntervals.engineOil.toString(),
  );
  final _gearOilIntervalController = TextEditingController(
    text: DefaultIntervals.gearOil.toString(),
  );
  final _vBeltIntervalController = TextEditingController(
    text: DefaultIntervals.vBelt.toString(),
  );

  // Error texts
  String? _modelError;
  String? _kmError;
  String? _engineOilError;
  String? _gearOilError;
  String? _vBeltError;

  bool _isLoading = false;
  bool _isInitialDataLoaded = false;

  bool get isEditMode => widget.vehicleId != null;
  String? get _firstError =>
      _modelError ??
      _kmError ??
      _distanceError ??
      _baselineErrors.values.firstOrNull ??
      _engineOilError ??
      _gearOilError ??
      _vBeltError;

  @override
  void initState() {
    super.initState();
    _updatePresetModelOptions();
    if (widget.firstMotor) {
      _drafts = ref.read(vehicleSetupDraftsProvider);
      _lifecycle = AppLifecycleListener(onPause: _writeDraft);
      unawaited(_restoreDraft());
    }
  }

  Map<String, TextEditingController> get _draftFields => {
    'model': _modelController,
    'name': _nameController,
    'plate': _plateController,
    'km': _kmController,
    'distance': _distanceController,
    'engineInterval': _engineOilIntervalController,
    'gearInterval': _gearOilIntervalController,
    'beltInterval': _vBeltIntervalController,
    ..._baselineControllers,
  };

  Future<void> _restoreDraft() async {
    _isLoading = true;
    try {
      final data = await _drafts!.read(widget.firstMotorUid!);
      if (!mounted) return;
      if (data.isNotEmpty) {
        _selectedBrand =
            VehiclePresets.brands
                .where((b) => b == data['brand'])
                .firstOrNull ??
            _selectedBrand;
        _isManualModel = data['manual'] == true;
        _updatePresetModelOptions();
        for (final field in _draftFields.entries) {
          final value = data[field.key];
          if (value is String) field.value.text = value;
        }
        _selectedPresetModel = _modelController.text;
        _purpose = RidingPurpose.values
            .where((p) => p.name == data['purpose'])
            .firstOrNull;
        _period =
            DistancePeriod.values
                .where((p) => p.name == data['period'])
                .firstOrNull ??
            DistancePeriod.day;
        final known = data['known'];
        if (known is List) {
          _known.addAll(ComponentType.values.where(known.contains));
        }
        _careStep =
            data['care'] == true &&
            int.tryParse(_kmController.text) != null &&
            _modelController.text.trim().isNotEmpty;
      }
    } catch (_) {
      // Form tetap bisa diisi jika draf lokal gagal dibaca.
    } finally {
      if (mounted) {
        for (final field in _draftFields.values) {
          field.addListener(_scheduleDraft);
        }
        setState(() {
          _draftReady = true;
          _isLoading = false;
        });
      }
    }
  }

  void _scheduleDraft() {
    if (!_draftReady || _isLoading) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 250), _writeDraft);
  }

  void _writeDraft() {
    if (!_draftReady) return;
    final data = <String, Object?>{
      for (final field in _draftFields.entries) field.key: field.value.text,
      'brand': _selectedBrand,
      'manual': _isManualModel,
      'purpose': _purpose?.name,
      'period': _period.name,
      'care': _careStep,
      'known': _known.toList(),
    };
    unawaited(
      _drafts!.write(widget.firstMotorUid!, data).catchError((Object _) {
        debugPrint('Draf motor belum tersimpan di perangkat.');
      }),
    );
  }

  void _showCareStep(bool value) {
    setState(() => _careStep = value);
    _draftTimer?.cancel();
    _writeDraft();
  }

  void _updatePresetModelOptions() {
    final availablePresets = VehiclePresets.models
        .where((m) => m.brand == _selectedBrand)
        .toList();

    if (availablePresets.isNotEmpty) {
      if (!_isManualModel) {
        _selectedPresetModel = availablePresets.first.model;
        _modelController.text = _selectedPresetModel;
      }
    } else {
      _isManualModel = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (isEditMode && !_isInitialDataLoaded && !_isLoading) {
      _loadExistingVehicle();
    }
  }

  Future<void> _loadExistingVehicle() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final repo = ref.read(vehicleRepositoryProvider);
      final vehicle = await repo.getVehicle(widget.vehicleId!);
      if (vehicle == null) {
        throw const VehicleException('Motor belum bisa dimuat.');
      }
      if (mounted) {
        _originalKm = vehicle.currentKm;
        _purpose = vehicle.usage.purpose;
        _period = vehicle.usage.period;
        _distanceController.text = vehicle.usage.distanceKm?.toString() ?? '';
        _selectedBrand = vehicle.brand;
        _modelController.text = vehicle.model;
        _nameController.text = vehicle.name;
        _plateController.text = vehicle.plate ?? '';
        _kmController.text = vehicle.currentKm.toString();

        final isKnownPreset = VehiclePresets.models.any(
          (m) => m.brand == vehicle.brand && m.model == vehicle.model,
        );

        if (isKnownPreset) {
          _isManualModel = false;
          _selectedPresetModel = vehicle.model;
        } else {
          _isManualModel = true;
        }

        // Ambil komponen untuk mengisi interval
        final components = await repo.watchComponents(vehicle.id).first;
        if (!mounted) return;
        for (final c in components) {
          final baseline = c.baselineKm;
          if (_baselineControllers.containsKey(c.type)) {
            _originalBaselines[c.type] = baseline;
            if (baseline != null) {
              _known.add(c.type);
              _baselineControllers[c.type]!.text = baseline.toString();
            }
          }
          if (c.type == ComponentType.engineOil) {
            _engineOilIntervalController.text = c.intervalKm.toString();
          } else if (c.type == ComponentType.gearOil) {
            _gearOilIntervalController.text = c.intervalKm.toString();
          } else if (c.type == ComponentType.vBelt) {
            _vBeltIntervalController.text = c.intervalKm.toString();
          }
        }
      }
    } catch (_) {
      _loadFailed = true;
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isInitialDataLoaded = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _draftTimer?.cancel();
    if (!_isLoading) _writeDraft();
    _modelController.dispose();
    _nameController.dispose();
    _plateController.dispose();
    _kmController.dispose();
    for (final controller in _baselineControllers.values) {
      controller.dispose();
    }
    _distanceController.dispose();
    _engineOilIntervalController.dispose();
    _gearOilIntervalController.dispose();
    _vBeltIntervalController.dispose();
    super.dispose();
  }

  bool _validateForm() {
    bool isValid = true;
    setState(() {
      _modelError = null;
      _kmError = null;
      _distanceError = null;
      _engineOilError = null;
      _gearOilError = null;
      _vBeltError = null;
      _baselineErrors.clear();

      final model = _modelController.text.trim();
      if (model.isEmpty) {
        _modelError = 'Model motor wajib diisi.';
        isValid = false;
      }

      final kmText = _kmController.text.replaceAll('.', '').trim();
      if (kmText.isEmpty) {
        _kmError = 'Angka KM speedometer wajib diisi.';
        isValid = false;
      } else {
        final kmVal = int.tryParse(kmText);
        if (kmVal == null || kmVal < 0) {
          _kmError =
              'Masukkan angka KM yang valid. Angka tidak boleh kurang dari 0.';
          isValid = false;
        } else if (_originalKm != null && kmVal < _originalKm!) {
          _kmError = 'KM total tidak boleh lebih kecil dari catatan terakhir.';
          isValid = false;
        }
      }

      final distance = _distanceController.text.trim();
      if (distance.isNotEmpty &&
          (!RegExp(r'^\d+$').hasMatch(distance) ||
              (int.tryParse(distance) ?? 0) <= 0)) {
        _distanceError = 'Isi perkiraan jarak dengan angka bulat lebih dari 0, atau kosongkan.';
        isValid = false;
      }

      if (!_careStep) return;
      final total = int.tryParse(kmText) ?? 0;
      for (final type in _known) {
        final km = int.tryParse(_baselineControllers[type]!.text.trim());
        if (km == null || km < 0 || km > total) {
          _baselineErrors[type] =
              'Isi KM penggantian ${ComponentType.getLabel(type)} antara 0 dan ${ServiceCalculator.formatKm(total)}.';
          isValid = false;
        }
      }
      final eOil = int.tryParse(_engineOilIntervalController.text.trim());
      if (eOil == null || eOil <= 0) {
        _engineOilError = 'Jarak penggantian oli mesin harus lebih dari 0 km.';
        isValid = false;
      }

      final gOil = int.tryParse(_gearOilIntervalController.text.trim());
      if (gOil == null || gOil <= 0) {
        _gearOilError = 'Jarak penggantian oli gardan harus lebih dari 0 km.';
        isValid = false;
      }

      final vBelt = int.tryParse(_vBeltIntervalController.text.trim());
      if (vBelt == null || vBelt <= 0) {
        _vBeltError = 'Jarak penggantian V-belt harus lebih dari 0 km.';
        isValid = false;
      }
    });

    return isValid;
  }

  Future<void> _submitForm() async {
    if (_isLoading || !_validateForm()) return;
    if (!_careStep) {
      FocusScope.of(context).unfocus();
      _showCareStep(true);
      return;
    }
    final initialKms = {
      for (final type in ComponentType.values)
        type: _known.contains(type)
            ? int.parse(_baselineControllers[type]!.text.trim())
            : null,
    };

    final brand = _selectedBrand;
    final model = _modelController.text.trim();
    final name = _nameController.text.trim();
    final plate = _plateController.text.trim();
    final currentKm = int.tryParse(_kmController.text.replaceAll('.', '')) ?? 0;
    final usage = VehicleUsage(
      purpose: _purpose,
      period: _period,
      distanceKm: int.tryParse(_distanceController.text.trim()),
    );

    final engineOilInterval =
        int.tryParse(_engineOilIntervalController.text.replaceAll('.', '')) ??
        DefaultIntervals.engineOil;
    final gearOilInterval =
        int.tryParse(_gearOilIntervalController.text.replaceAll('.', '')) ??
        DefaultIntervals.gearOil;
    final vBeltInterval =
        int.tryParse(_vBeltIntervalController.text.replaceAll('.', '')) ??
        DefaultIntervals.vBelt;

    final customIntervals = {
      ComponentType.engineOil: engineOilInterval,
      ComponentType.gearOil: gearOilInterval,
      ComponentType.vBelt: vBeltInterval,
    };

    setState(() => _isLoading = true);

    try {
      final controller = ref.read(vehicleControllerProvider);

      if (isEditMode) {
        final status = await controller.updateVehicle(
          vehicleId: widget.vehicleId!,
          brand: brand,
          model: model,
          name: name.isNotEmpty ? name : '$brand $model',
          plate: plate.isNotEmpty ? plate : null,
          currentKm: currentKm == _originalKm ? null : currentKm,
          initialServiceKms: Map.fromEntries(
            initialKms.entries.where(
              (e) => _originalBaselines[e.key] != e.value,
            ),
          ),
          usage: usage,
          customIntervals: customIntervals,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                status == SaveStatus.queued
                    ? 'Perubahan tersimpan di HP. Akan dikirim otomatis saat internet tersedia.'
                    : 'Data motor berhasil diperbarui.',
              ),
            ),
          );
          context.pop();
        }
      } else {
        _draftTimer?.cancel();
        _writeDraft();
        final drafts = _drafts;
        final owner = widget.firstMotorUid;
        final result = await controller.addVehicle(
          brand: brand,
          model: model,
          name: name.isNotEmpty ? name : '$brand $model',
          plate: plate.isNotEmpty ? plate : null,
          currentKm: currentKm,
          initialServiceKms: initialKms,
          firstMotor: widget.firstMotor,
          usage: usage,
          customIntervals: customIntervals,
        );
        if (owner != null) {
          _draftReady = false;
          unawaited(drafts!.clear(owner).catchError((Object _) {}));
        }
        if (mounted) {
          ref.read(selectedVehicleIdProvider.notifier).select(result.value);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.status == SaveStatus.queued
                    ? 'Motor tersimpan di HP. Akan dikirim otomatis saat internet tersedia.'
                    : 'Motor berhasil didaftarkan!',
              ),
            ),
          );
          if (!widget.firstMotor) context.pop();
        }
      }
    } on VehicleException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      debugPrint('Gagal menyimpan data motor: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Data motor belum berhasil disimpan. Periksa koneksi internet, lalu coba lagi.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _sectionHeader(IconData icon, String title, {bool optional = false}) {
    return Row(children: [
      Icon(icon, color: AppColors.primary, size: 20),
      const SizedBox(width: AppSpacing.xs),
      Expanded(child: Text(title, style: AppTypography.labelCaps(color: AppColors.onSurfaceVariant))),
      const SizedBox(width: AppSpacing.sm),
      DecoratedBox(
        decoration: BoxDecoration(
          color: optional ? AppColors.surfaceContainer : AppColors.tertiaryContainer.withValues(alpha: 0.2),
          borderRadius: AppShapes.roundedFull,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
          child: Text(optional ? 'Opsional' : 'Wajib',
              style: AppTypography.labelCaps(color: optional ? AppColors.onSurfaceVariant : AppColors.tertiary)),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final availablePresets = VehiclePresets.models
        .where((m) => m.brand == _selectedBrand)
        .toList();

    return PopScope(
      canPop: !_careStep && !_isLoading,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _careStep && !_isLoading) _showCareStep(false);
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          scrolledUnderElevation: 1,
          title: Text(
            widget.firstMotor
                ? 'Siapkan motor pertama'
                : isEditMode
                ? 'Ubah Data Motor'
                : 'Tambah Motor',
            style: AppTypography.headlineSm(),
          ),
          leading: IconButton(
            icon: Icon(
              widget.firstMotor && !_careStep
                  ? Symbols.logout
                  : Symbols.arrow_back,
            ),
            onPressed: _isLoading
                ? null
                : () async {
                    if (_careStep) {
                      _showCareStep(false);
                    } else if (widget.firstMotor) {
                      await ref.read(authRepositoryProvider).signOut();
                    } else {
                      context.pop();
                    }
                  },
            tooltip: widget.firstMotor && !_careStep
                ? 'Keluar dari akun'
                : 'Kembali',
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _loadFailed
            ? Center(
                child: TextButton(
                  onPressed: _loadExistingVehicle,
                  child: const Text('Data motor belum bisa dimuat. Coba lagi'),
                ),
              )
            : SafeArea(
                child: ListView(
                  key: ValueKey(_careStep),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md,
                  ),
                  children: [
                    Text(
                      'Langkah ${widget.firstMotor ? (_careStep ? 3 : 2) : (_careStep ? 2 : 1)} dari ${widget.firstMotor ? 3 : 2}',
                      style: AppTypography.labelMd(color: AppColors.primary),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    LinearProgressIndicator(
                      value: _careStep
                          ? 1
                          : widget.firstMotor
                          ? 2 / 3
                          : 0.5,
                      borderRadius: AppShapes.roundedFull,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _careStep ? 'Perawatan awal' : 'Kenali motormu',
                      style: AppTypography.headlineLg(),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _careStep
                          ? 'Isi KM penggantian yang Anda ingat. Sesuaikan jarak antar penggantian dengan buku manual motor.'
                          : 'Isi KM total yang terlihat di panel motor dan kebiasaan pemakaian Anda.',
                      style: AppTypography.bodyMd(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    if (!_careStep) ...[
                      // SEKSI 1: Spesifikasi Pabrikan
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(Symbols.sports_motorsports, 'MEREK & MODEL MOTOR'),
                            const Divider(
                              height: 24,
                              color: AppColors.surfaceContainer,
                            ),

                            // Pilihan Merek
                            Text('Merek motor', style: AppTypography.labelMd()),
                            const SizedBox(height: AppSpacing.xs),
                            DropdownButtonFormField<String>(
                              key: ValueKey(_selectedBrand),
                              initialValue: _selectedBrand,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: AppColors.surfaceContainerLow,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: AppShapes.roundedDefault,
                                  borderSide: const BorderSide(
                                    color: AppColors.outlineVariant,
                                  ),
                                ),
                              ),
                              items: VehiclePresets.brands.map((brand) {
                                return DropdownMenuItem<String>(
                                  value: brand,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 24,
                                        alignment: Alignment.center,
                                        decoration: const BoxDecoration(
                                          color: AppColors.primaryFixed,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          brand[0],
                                          style: AppTypography.labelCaps(
                                            color: AppColors.onPrimaryFixed,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(
                                        brand,
                                        style: AppTypography.bodyMd(
                                          color: AppColors.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (newBrand) {
                                if (newBrand != null) {
                                  setState(() {
                                    _selectedBrand = newBrand;
                                    _updatePresetModelOptions();
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Pilihan Model: Preset vs Ketik Manual
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Model motor',
                                  style: AppTypography.labelMd(),
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      _isManualModel = !_isManualModel;
                                      if (!_isManualModel) {
                                        _updatePresetModelOptions();
                                      }
                                    });
                                  },
                                  child: Text(
                                    _isManualModel
                                        ? 'Pilih dari daftar'
                                        : 'Ketik Manual',
                                    style: AppTypography.labelCaps(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!_isManualModel &&
                                availablePresets.isNotEmpty) ...[
                              DropdownButtonFormField<String>(
                                key: ValueKey(
                                  '${_selectedBrand}_$_selectedPresetModel',
                                ),
                                initialValue:
                                    availablePresets.any(
                                      (m) => m.model == _selectedPresetModel,
                                    )
                                    ? _selectedPresetModel
                                    : availablePresets.first.model,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: AppColors.surfaceContainerLow,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.sm,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: AppShapes.roundedDefault,
                                    borderSide: const BorderSide(
                                      color: AppColors.outlineVariant,
                                    ),
                                  ),
                                ),
                                items: availablePresets.map((preset) {
                                  return DropdownMenuItem<String>(
                                    value: preset.model,
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Symbols.moped,
                                          size: 20,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Text(
                                          preset.model,
                                          style: AppTypography.bodyMd(),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() {
                                      _selectedPresetModel = val;
                                      _modelController.text = val;
                                      _modelError = null;
                                    });
                                  }
                                },
                              ),
                            ] else ...[
                              AppTextField(
                                controller: _modelController,
                                hintText: 'Contoh: Vario 160 eSP+, Beat Street',
                                errorText: _modelError,
                                prefixIcon: const Icon(
                                  Symbols.moped,
                                  color: AppColors.primary,
                                ),
                                onChanged: (_) {
                                  if (_modelError != null) {
                                    setState(() => _modelError = null);
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // SEKSI 2: Identitas Kendaraan
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(Symbols.badge, 'IDENTITAS KENDARAAN', optional: true),
                            const Divider(
                              height: 24,
                              color: AppColors.surfaceContainer,
                            ),

                            // Plat Nomor
                            Text(
                              'Nomor Polisi (Plat)',
                              style: AppTypography.labelMd(),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AppTextField(
                              controller: _plateController,
                              hintText: 'Contoh: B 1234 KLS',
                              prefixIcon: const Icon(
                                Symbols.pin,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Nama Panggilan Motor
                            Text(
                              'Nama Panggilan Motor',
                              style: AppTypography.labelMd(),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AppTextField(
                              controller: _nameController,
                              hintText: 'Contoh: Si Merah, Motor Harian',
                              prefixIcon: const Icon(
                                Symbols.tag,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Opsional. Jika kosong, nama model akan digunakan sebagai nama utama.',
                              style: AppTypography.bodySm(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // SEKSI 3: Speedometer KM Saat Ini
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeader(Symbols.speed, 'KM MOTOR SAAT INI'),
                            const Divider(
                              height: 24,
                              color: AppColors.surfaceContainer,
                            ),
                            Text(
                              'KM total di panel motor (odometer)',
                              style: AppTypography.labelMd(),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AppTextField(
                              controller: _kmController,
                              hintText: 'Misal: 14280',
                              errorText: _kmError,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              prefixIcon: const Icon(
                                Symbols.speed,
                                color: AppColors.primary,
                              ),
                              suffix: Padding(
                                padding: const EdgeInsets.only(
                                  right: AppSpacing.sm,
                                ),
                                child: Text(
                                  'KM',
                                  style: AppTypography.labelMd(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              onChanged: (_) {
                                if (_kmError != null) {
                                  setState(() => _kmError = null);
                                }
                              },
                            ),
                            const Divider(
                              height: AppSpacing.xl,
                              color: AppColors.surfaceContainer,
                            ),
                            VehicleUsageFields(
                              purpose: _purpose,
                              period: _period,
                              distanceController: _distanceController,
                              distanceError: _distanceError,
                              onPurposeChanged: (value) {
                                setState(() => _purpose = value);
                                _scheduleDraft();
                              },
                              onPeriodChanged: (value) {
                                setState(() => _period = value);
                                _scheduleDraft();
                              },
                              onDistanceChanged: (_) {
                                if (_distanceError != null) {
                                  setState(() => _distanceError = null);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ] else ...[
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ringkasan motor',
                              style: AppTypography.labelMd(
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '$_selectedBrand ${_modelController.text.trim()}',
                              style: AppTypography.headlineSm(),
                            ),
                            Text(
                              '${ServiceCalculator.formatKm(int.parse(_kmController.text.trim()))} km pada panel motor',
                              style: AppTypography.bodyMd(),
                            ),
                            if (_purpose != null)
                              Text(
                                _purpose!.label,
                                style: AppTypography.bodyMd(),
                              ),
                            if (_distanceController.text.trim().isNotEmpty)
                              Text(
                                '${_distanceController.text.trim()} km ${_period.label.toLowerCase()}',
                                style: AppTypography.bodyMd(),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (isEditMode)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Text(
                            'Catatan penggantian di riwayat servis tetap diutamakan.',
                            style: AppTypography.bodySm(),
                          ),
                        ),
                      for (final type in ComponentType.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: InitialServiceFields(
                            type: type,
                            known: _known.contains(type),
                            onKnownChanged: (known) => setState(() {
                              if (known) {
                                _known.add(type);
                              } else {
                                _known.remove(type);
                                _baselineErrors.remove(type);
                              }
                              _scheduleDraft();
                            }),
                            kmController: _baselineControllers[type]!,
                            kmError: _baselineErrors[type],
                            intervalController: switch (type) {
                              ComponentType.engineOil =>
                                _engineOilIntervalController,
                              ComponentType.gearOil =>
                                _gearOilIntervalController,
                              _ => _vBeltIntervalController,
                            },
                            intervalError: switch (type) {
                              ComponentType.engineOil => _engineOilError,
                              ComponentType.gearOil => _gearOilError,
                              _ => _vBeltError,
                            },
                          ),
                        ),
                    ],

                    // Tombol Simpan
                    if (_firstError case final error?) ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: AppTypography.bodySm(color: AppColors.error),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    AppButton(
                      text: !_careStep
                          ? 'Lanjut ke perawatan'
                          : isEditMode
                          ? 'Simpan Perubahan'
                          : 'Simpan & Pantau Motor',
                      isLoading: _isLoading,
                      icon: const Icon(
                        Symbols.arrow_forward,
                        size: 20,
                        color: AppColors.onPrimary,
                      ),
                      onPressed: _submitForm,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
      ),
    );
  }
}
