import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/token_storage.dart';
import '../models/user.dart';
import '../repositories/ekub_repository.dart';
import '../services/push_notification_service.dart';

class AuthState {
  const AuthState({
    this.user,
    this.isChecking = false,
    this.error,
  });

  final AppUser? user;
  final bool isChecking;
  final String? error;

  bool get isAuthenticated => user != null;
  bool get isCollector => user?.role == 'COLLECTOR';
  bool get isMember => user?.role == 'MEMBER';
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repo, this._storage, this._push)
      : super(const AuthState(isChecking: true)) {
    restoreSession();
  }

  final EkubRepository _repo;
  final TokenStorage _storage;
  final PushNotificationService _push;

  Future<void> restoreSession() async {
    state = const AuthState(isChecking: true);
    try {
      final token = await _storage.readToken();
      if (token == null || token.isEmpty) {
        state = const AuthState(isChecking: false);
        return;
      }
      final user = await _repo.fetchMe();
      state = AuthState(user: user, isChecking: false);
      await _push.syncToken();
    } catch (_) {
      await _storage.clearToken();
      state = const AuthState(isChecking: false);
    }
  }

  Future<bool> login(String phone, String pin) async {
    state = const AuthState(isChecking: true);
    try {
      final result = await _repo.login(phone, pin);
      await _storage.writeToken(result.token);
      state = AuthState(user: result.user, isChecking: false);
      await _push.syncToken();
      return true;
    } catch (e) {
      state = AuthState(isChecking: false, error: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    await _push.clearToken();
    try {
      await _repo.logout();
    } catch (_) {}
    await _storage.clearToken();
    state = const AuthState(isChecking: false);
  }
}

final authProvider = StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(
    ref.watch(ekubRepositoryProvider),
    ref.watch(tokenStorageProvider),
    ref.watch(pushNotificationServiceProvider),
  );
});
