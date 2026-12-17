import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../repositories/auth_repository.dart';

/// Provides a singleton [AuthRepository] backed by [FirebaseAuth].
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(FirebaseAuth.instance),
);

/// Exposes the Firebase auth state as a stream of [User?].
/// Emits `null` when the user is signed out.
final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

final firstMotorSetupProvider = StreamProvider.autoDispose.family<bool, User>(
  (ref, user) => ref.watch(authRepositoryProvider).watchFirstMotorSetup(user),
);
