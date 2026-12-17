import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../core/save_status.dart';
import '../../../core/red_zone_calculator.dart';
import '../../../core/vehicle_components.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_motion.dart';
import '../../../shared/theme/app_shapes.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/app_bottom_nav_bar.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_entrance.dart';
import '../../auth/viewmodels/auth_providers.dart';
import '../../vehicles/models/vehicle_component_model.dart';
import '../../vehicles/models/vehicle_model.dart';
import '../../vehicles/viewmodels/vehicle_providers.dart';
import '../../notifications/viewmodels/notification_providers.dart';
import '../../odometer/viewmodels/odometer_providers.dart';
import '../../notifications/views/notification_permission_banner.dart';
import '../../profile/models/user_profile_model.dart';
import '../../profile/viewmodels/profile_providers.dart';
import '../../chatbot/views/chat_screen.dart';
import '../../reports/views/monthly_report_screen.dart';
import '../../service/views/service_form_screen.dart';
import '../../service/views/service_history_screen.dart';
import 'widgets/component_health_card.dart';
import 'widgets/vehicle_hero_card.dart';

/// Layar Dashboard utama dengan Carousel Kendaraan sesuai docs/SPEC.md (F2)
/// dan acuan visual docs/design/beranda_status_motor_2
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  late PageController _pageController;
  int _currentPageIndex = 0;
  int _currentNavIndex = 0;
  bool _isUserSwiping = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(notificationSchedulerProvider)
          .syncSelectedVehicleNotifications();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index, List<Vehicle> vehicles) {
    _isUserSwiping = true;
    setState(() => _currentPageIndex = index);
    if (index >= 0 && index < vehicles.length) {
      ref.read(selectedVehicleIdProvider.notifier).select(vehicles[index].id);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isUserSwiping = false;
    });
  }

  Future<void> _confirmDeleteVehicle(Vehicle vehicle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppShapes.roundedDefault,
        ),
        title: const Row(
          children: [
            Icon(Symbols.warning, color: AppColors.error),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Hapus Motor?')),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus motor "${vehicle.displayName}"? Semua catatan servis dan angka KM motor ini akan dihapus permanen.',
          style: AppTypography.bodyMd(),
        ),
        actions: [
          TextButton(
            onPressed: () => ctx.pop(false),
            child: Text(
              'Batal',
              style: AppTypography.labelMd(color: AppColors.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onError,
              shape: AppShapes.shapePill,
            ),
            onPressed: () => ctx.pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final status = await ref
            .read(vehicleControllerProvider)
            .deleteVehicle(vehicle.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == SaveStatus.queued
                  ? 'Penghapusan motor "${vehicle.displayName}" tersimpan di HP. Akan dikirim otomatis saat internet tersedia.'
                  : 'Motor "${vehicle.displayName}" berhasil dihapus.',
            ),
          ),
        );
      } catch (e) {
        debugPrint('Gagal menghapus motor: $e');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Motor belum berhasil dihapus. Periksa koneksi internet, lalu coba lagi.',
            ),
          ),
        );
      }
    }
  }

  void _showSettingsMenu(BuildContext context, Vehicle? activeVehicle) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: AppShapes.roundedFull,
                ),
              ),
              if (activeVehicle != null) ...[
                ListTile(
                  leading: const Icon(Symbols.edit, color: AppColors.primary),
                  title: Text(
                    'Ubah Data Motor (${activeVehicle.displayName})',
                    style: AppTypography.bodyMd(color: AppColors.onSurface),
                  ),
                  onTap: () {
                    ctx.pop();
                    context.push('/vehicles/edit/${activeVehicle.id}');
                  },
                ),
                ListTile(
                  leading: const Icon(Symbols.delete, color: AppColors.error),
                  title: Text(
                    'Hapus Motor Ini',
                    style: AppTypography.bodyMd(color: AppColors.error),
                  ),
                  onTap: () {
                    ctx.pop();
                    _confirmDeleteVehicle(activeVehicle);
                  },
                ),
                const Divider(),
              ],
              ListTile(
                leading: const Icon(
                  Symbols.add_circle,
                  color: AppColors.primary,
                ),
                title: Text(
                  'Tambah Motor',
                  style: AppTypography.bodyMd(color: AppColors.onSurface),
                ),
                onTap: () {
                  ctx.pop();
                  context.push('/vehicles/add');
                },
              ),
              ListTile(
                leading: const Icon(
                  Symbols.account_circle,
                  color: AppColors.primary,
                ),
                title: Text(
                  'Profil & Pengaturan',
                  style: AppTypography.bodyMd(color: AppColors.onSurface),
                ),
                onTap: () {
                  ctx.pop();
                  context.push('/profile');
                },
              ),
              ListTile(
                leading: const Icon(
                  Symbols.logout,
                  color: AppColors.onSurfaceVariant,
                ),
                title: Text(
                  'Keluar dari Akun',
                  style: AppTypography.bodyMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                onTap: () async {
                  ctx.pop();
                  try {
                    await ref.read(authRepositoryProvider).signOut();
                  } catch (e) {
                    debugPrint('Gagal keluar dari akun: $e');
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Belum berhasil keluar dari akun. Periksa koneksi internet, lalu coba lagi.',
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesStreamProvider);
    final activeVehicle = ref.watch(selectedVehicleProvider);
    final profile = ref.watch(currentProfileProvider).asData?.value;

    // Sinkronkan halaman PageView hanya jika motor dipilih secara eksternal (bukan saat user swipe)
    ref.listen<String?>(selectedVehicleIdProvider, (prev, next) {
      if (_isUserSwiping) return;
      if (next == null) return;
      final vehicles = vehiclesAsync.asData?.value ?? [];
      final targetIndex = vehicles.indexWhere((Vehicle v) => v.id == next);
      if (targetIndex != -1 &&
          targetIndex != _currentPageIndex &&
          _pageController.hasClients) {
        _pageController.animateToPage(
          targetIndex,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
        _currentPageIndex = targetIndex;
      }
    });

    Widget bodyWidget;
    PreferredSizeWidget? appBarWidget;

    if (_currentNavIndex == 1) {
      bodyWidget = ServiceFormScreen(
        vehicleId: activeVehicle?.id,
        onSavedSuccess: () {
          setState(() => _currentNavIndex = 4);
        },
      );
    } else if (_currentNavIndex == 2) {
      bodyWidget = const MonthlyReportScreen();
    } else if (_currentNavIndex == 3) {
      bodyWidget = const ChatScreen();
    } else if (_currentNavIndex == 4) {
      bodyWidget = const ServiceHistoryScreen();
    } else {
      appBarWidget = AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icons/app_logo.png',
                width: 36,
                height: 36,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MotoCare',
                  style: AppTypography.headlineSm().copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (activeVehicle != null)
                  Text(
                    activeVehicle.displayName,
                    style: AppTypography.labelCaps(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          if (profile != null) ...[
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primaryFixed,
                child: Text(
                  profile.initial,
                  style: AppTypography.labelMd(color: AppColors.primary),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          IconButton(
            icon: const Icon(Symbols.settings),
            tooltip: 'Pengaturan & Opsi Motor',
            onPressed: () => _showSettingsMenu(context, activeVehicle),
          ),
        ],
      );

      bodyWidget = vehiclesAsync.when(
        data: (vehicles) {
          if (vehicles.isEmpty) {
            return _buildEmptyState(context, profile);
          }
          return _buildDashboardContent(
            context,
            vehicles,
            activeVehicle,
            profile,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) {
          debugPrint('Gagal memuat data kendaraan: $err');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                'Data motor belum berhasil dimuat. Periksa koneksi internet, lalu coba lagi.',
                style: AppTypography.bodyMd(color: AppColors.error),
                textAlign: TextAlign.center,
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: appBarWidget,
      // Efek memudar saat berpindah tab bawah
      body: AnimatedSwitcher(
        duration: AppMotion.isReduced(context)
            ? Duration.zero
            : AppMotion.fast * 2,
        switchInCurve: AppMotion.curve,
        switchOutCurve: AppMotion.curve,
        child: KeyedSubtree(
          key: ValueKey<int>(_currentNavIndex),
          child: bodyWidget,
        ),
      ),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentNavIndex,
        onTap: (index) {
          setState(() => _currentNavIndex = index);
        },
      ),
    );
  }

  /// Empty state ketika belum ada motor yang terdaftar
  Widget _buildEmptyState(BuildContext context, UserProfile? profile) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (profile != null) ...[
                _GreetingText(
                  profile.displayName,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Symbols.two_wheeler,
                  size: 48,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Belum Ada Motor Terdaftar',
                style: AppTypography.headlineMd(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Tambahkan motor pertama Anda untuk mencatat servis dan melihat perkiraan jadwal ganti oli serta V-belt.',
                style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                text: 'Tambah Motor',
                icon: const Icon(
                  Symbols.add,
                  color: AppColors.onPrimary,
                  size: 20,
                ),
                onPressed: () => context.push('/vehicles/add'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Konten Dashboard dengan Carousel Motor
  Widget _buildDashboardContent(
    BuildContext context,
    List<Vehicle> vehicles,
    Vehicle? activeVehicle,
    UserProfile? profile,
  ) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      children: [
        if (profile != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: _GreetingText(profile.displayName),
          ),

        // Banner Izin Notifikasi (F6) jika belum diizinkan
        const NotificationPermissionBanner(),

        // Header Carousel & Indikator
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Kendaraan Anda (${vehicles.length})',
                style: AppTypography.headlineSm(),
              ),
              TextButton.icon(
                onPressed: () => context.push('/vehicles/add'),
                icon: const Icon(Symbols.add, size: 18),
                label: const Text('Tambah Motor'),
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        // Carousel Kartu Motor (PageView)
        AppEntrance(
          index: 0,
          child: SizedBox(
            height: 335,
            child: PageView.builder(
              controller: _pageController,
              itemCount: vehicles.length,
              onPageChanged: (index) => _onPageChanged(index, vehicles),
              itemBuilder: (context, index) {
                final vehicle = vehicles[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: VehicleHeroCard(
                    vehicle: vehicle,
                    itemNumber: index + 1,
                    totalItems: vehicles.length,
                  ),
                );
              },
            ),
          ),
        ),

        // Dot Page Indicator
        if (vehicles.length > 1) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(vehicles.length, (idx) {
              final isSelected = idx == _currentPageIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: isSelected ? 20 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.outlineVariant,
                  borderRadius: AppShapes.roundedFull,
                ),
              );
            }),
          ),
        ],

        const SizedBox(height: AppSpacing.lg),

        // Perkiraan jadwal servis komponen (docs/SPEC.md F3)
        if (activeVehicle != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: _buildComponentHealthSection(context, activeVehicle),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Section Petunjuk Fitur
        AppEntrance(
          index: 5,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              backgroundColor: AppColors.surfaceContainerLow,
              borderColor: AppColors.outlineVariant.withValues(alpha: 0.4),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Symbols.swipe,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Geser Kartu Motor',
                          style: AppTypography.labelMd().copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Geser ke kiri atau kanan untuk beralih antar motor. Seluruh data dashboard akan berganti otomatis.',
                          style: AppTypography.bodySm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Seksi tiga kartu status kesehatan komponen motor (F3)
  Widget _buildComponentHealthSection(
    BuildContext context,
    Vehicle activeVehicle,
  ) {
    final componentsAsync = ref.watch(
      vehicleComponentsStreamProvider(activeVehicle.id),
    );
    final components = componentsAsync.asData?.value ?? [];
    final dailyKm = ref.watch(selectedVehicleDailyAverageKmProvider);

    final orderedTypes = ComponentType.values; // [engine_oil, gear_oil, v_belt]

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Perkiraan jadwal servis komponen',
              style: AppTypography.headlineSm(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Column(
          children: orderedTypes.indexed.map((entry) {
            final (i, type) = entry;
            final storedComponent = components.where((c) => c.type == type).firstOrNull;
            final comp = storedComponent ??
                VehicleComponent(
                  type: type,
                  intervalKm: DefaultIntervals.forType(type),
                  lastServiceKm: null,
                  baselineKm: null,
                );
            // Kartu komponen muncul bergantian setelah kartu motor
            return AppEntrance(
              key: ValueKey<String>('${activeVehicle.id}-${comp.type}'),
              index: i + 1,
              child: ComponentHealthCard(
                componentType: comp.type,
                intervalKm: comp.intervalKm,
                lastServiceKm: comp.lastServiceKm,
                currentKm: activeVehicle.currentKm,
                reminderDate: dailyKm == null || comp.lastServiceKm == null ? null : upcomingRedZoneDate(
                  intervalKm: comp.intervalKm,
                  currentKm: activeVehicle.currentKm,
                  lastServiceKm: comp.lastServiceKm!,
                  dailyAverageKm: dailyKm,
                ),
                hasPendingWrites: comp.hasPendingWrites,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ServiceFormScreen(
                        vehicleId: activeVehicle.id,
                        initialComponentType: comp.type,
                      ),
                    ),
                  );
                },
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

/// Sapaan nama pengguna di Beranda (F2).
class _GreetingText extends StatelessWidget {
  const _GreetingText(this.name, {this.textAlign = TextAlign.start});

  final String name;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return Text(
      'Halo, $name',
      style: AppTypography.headlineSm(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
    );
  }
}
