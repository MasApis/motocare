import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'features/admin/views/admin_users_screen.dart';
import 'features/auth/viewmodels/auth_providers.dart';
import 'features/auth/views/login_screen.dart';
import 'features/chatbot/views/chat_screen.dart';
import 'features/dashboard/views/dashboard_screen.dart';
import 'features/notifications/services/notification_service.dart';
import 'features/profile/viewmodels/profile_providers.dart';
import 'features/profile/views/disabled_account_screen.dart';
import 'features/profile/views/profile_screen.dart';
import 'features/reports/views/monthly_report_screen.dart';
import 'features/service/views/service_form_screen.dart';
import 'features/service/views/service_history_screen.dart';
import 'features/vehicles/views/vehicle_form_screen.dart';
import 'firebase_options.dart';
import 'shared/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Muat nama hari/bulan Indonesia. Tanpa ini semua DateFormat('...', 'id_ID')
  // gagal dan tanggal jatuh ke format Inggris (mis. "5 May 2025").
  await initializeDateFormatting('id_ID', null);

  //mengambil blok 'android'
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleDeviceCheckProvider(),
    );
  } catch (e) {
    debugPrint('Inisialisasi FirebaseAppCheck dilewati/gagal: $e');
  }

  try {
    await NotificationService().initialize();
  } catch (e) {
    debugPrint('Inisialisasi NotificationService dilewati/gagal: $e');
  }

  runApp(const ProviderScope(child: MotoCareApp()));
}

class MotoCareApp extends ConsumerWidget {
  const MotoCareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'MotoCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }

  static GoRouter buildRouter(Ref ref) {
    final authNotifier = _AuthNotifier(ref);
    ref.onDispose(authNotifier.dispose);

    return GoRouter(
      refreshListenable: authNotifier,
      redirect: (BuildContext context, GoRouterState state) {
        final authState = ref.read(authStateProvider);
        final isLoggedIn = authState.asData?.value != null;
        final isOnLogin = state.matchedLocation == '/login';

        // Belum masuk → arahkan ke login
        if (!isLoggedIn && !isOnLogin) return '/login';

        // Sudah masuk tapi di halaman login → arahkan ke beranda
        if (isLoggedIn && isOnLogin) return '/';

        return null;
      },
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) =>
              const _AccountHome(),
        ),
        GoRoute(
          path: '/login',
          builder: (BuildContext context, GoRouterState state) =>
              const LoginScreen(),
        ),
        GoRoute(
          path: '/vehicles/add',
          builder: (BuildContext context, GoRouterState state) =>
              const VehicleFormScreen(),
        ),
        GoRoute(
          path: '/vehicles/edit/:id',
          builder: (BuildContext context, GoRouterState state) {
            final vehicleId = state.pathParameters['id'];
            return VehicleFormScreen(vehicleId: vehicleId);
          },
        ),
        GoRoute(
          path: '/service/add',
          builder: (BuildContext context, GoRouterState state) {
            final vehicleId = state.uri.queryParameters['vehicleId'];
            final componentType = state.uri.queryParameters['componentType'];
            return ServiceFormScreen(
              vehicleId: vehicleId,
              initialComponentType: componentType,
            );
          },
        ),
        GoRoute(
          path: '/service/history',
          builder: (BuildContext context, GoRouterState state) =>
              const ServiceHistoryScreen(),
        ),
        GoRoute(
          path: '/reports',
          builder: (BuildContext context, GoRouterState state) =>
              const MonthlyReportScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (BuildContext context, GoRouterState state) =>
              const ProfileScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (BuildContext context, GoRouterState state) =>
              const AdminUsersScreen(),
        ),
        GoRoute(
          path: '/chat',
          builder: (BuildContext context, GoRouterState state) =>
              const ChatScreen(showBackButton: true),
        ),
      ],
    );
  }
}

class _AccountHome extends ConsumerWidget {
  const _AccountHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Lengkapi dokumen profil (email, nama) sekali per akun.
    ref.watch(profileBootstrapProvider(user));
    // Akun yang dinonaktifkan admin tidak bisa membuka Beranda.
    if (ref.watch(currentProfileProvider).asData?.value?.disabled == true) {
      return const DisabledAccountScreen();
    }
    final setup = firstMotorSetupProvider(user);
    return ref
        .watch(setup)
        .when(
          data: (pending) => pending
              ? VehicleFormScreen(
                  key: ValueKey(user.uid),
                  firstMotorUid: user.uid,
                )
              : const DashboardScreen(),
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => ref.invalidate(setup),
                child: const Text(
                  'Persiapan akun belum bisa dimuat. Coba lagi',
                ),
              ),
            ),
          ),
        );
  }
}

/// Router aplikasi dibuat sekali per ProviderScope. Kalau dibangun di dalam
/// `build()`, riwayat navigasi ter-reset dan listener auth menumpuk.
final routerProvider = Provider<GoRouter>(
  (ref) => MotoCareApp.buildRouter(ref),
);

/// Notifier yang memberitahu GoRouter saat status auth berubah
class _AuthNotifier extends ChangeNotifier {
  _AuthNotifier(Ref ref) {
    _subscription = ref.listen(authStateProvider, (_, _) {
      notifyListeners();
    });
  }

  late final ProviderSubscription<AsyncValue<User?>> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}
