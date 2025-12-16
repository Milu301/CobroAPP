import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../api/api_error.dart';
import '../app_bus.dart';
import 'session.dart';
import 'session_repository.dart';
import 'session_store.dart';
import '../utils/device_id.dart';
import '../location/location_controller.dart';

enum AuthStatus {
  unknown,
  unauthenticated,
  admin,
  vendor,
  subscriptionExpired,
  deviceMismatch,
}

class AuthState {
  final AuthStatus status;
  final Session? session;
  final String? message;

  const AuthState({
    required this.status,
    this.session,
    this.message,
  });
}

class AuthController extends StateNotifier<AuthState> {
  final SessionRepository sessionRepo;
  final ApiClient api;

  StreamSubscription<AppEvent>? _sub;
  LocationController? _location;

  AuthController({required this.sessionRepo, required this.api})
      : super(const AuthState(status: AuthStatus.unknown)) {
    _sub = AppBus.stream.listen((event) {
      if (event is UnauthorizedEvent) {
        logout();
      } else if (event is BlockingAuthEvent) {
        _block(event.code, event.message);
      }
    });
    _init();
  }

  Future<void> _init() async {
    final s = await sessionRepo.read();
    if (s == null) {
      SessionStore.clear();
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    SessionStore.set(s);

    if (s.role == 'vendor' && s.vendorId != null) {
      _location = LocationController(api: api, vendorId: s.vendorId!);
      await _location?.start();
      state = AuthState(status: AuthStatus.vendor, session: s);
      return;
    }

    state = AuthState(status: AuthStatus.admin, session: s);
  }

  Future<void> logout() async {
    await _location?.stop();
    _location = null;

    SessionStore.clear();
    await sessionRepo.clear();

    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void _block(String code, String message) {
    _location?.stop();
    _location = null;

    SessionStore.clear();
    sessionRepo.clear();

    if (code == 'SUBSCRIPTION_EXPIRED') {
      state = AuthState(status: AuthStatus.subscriptionExpired, message: message);
    } else if (code == 'DEVICE_MISMATCH') {
      state = AuthState(status: AuthStatus.deviceMismatch, message: message);
    } else {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<ApiError?> loginAdmin(String email, String password) async {
    try {
      final body = await api
          .loginAdmin(email: email, password: password)
          .timeout(const Duration(seconds: 12));

      final err = api.extractError(body);
      if (err != null) {
        if (err.code == 'SUBSCRIPTION_EXPIRED') _block(err.code, err.message);
        return err;
      }

      final data = (body['data'] as Map?)?.cast<String, dynamic>() ?? {};
      final token = (data['token'] ?? '').toString();
      final admin = (data['admin'] as Map?)?.cast<String, dynamic>() ?? {};
      final adminId = (admin['id'] ?? '').toString();

      if (token.isEmpty || adminId.isEmpty) {
        return const ApiError(code: 'INTERNAL_ERROR', message: 'Respuesta inválida del servidor');
      }

      final s = Session(token: token, role: 'admin', adminId: adminId);
      SessionStore.set(s);
      await sessionRepo.save(s);

      state = AuthState(status: AuthStatus.admin, session: s);
      return null;
    } catch (_) {
      return const ApiError(code: 'INTERNAL_ERROR', message: 'No se pudo conectar al backend');
    }
  }

  Future<ApiError?> loginVendor(String email, String password) async {
    try {
      final deviceId = await DeviceId.getStableId();

      final body = await api
          .loginVendor(email: email, password: password, deviceId: deviceId)
          .timeout(const Duration(seconds: 12));

      final err = api.extractError(body);
      if (err != null) {
        if (err.code == 'SUBSCRIPTION_EXPIRED' || err.code == 'DEVICE_MISMATCH') {
          _block(err.code, err.message);
        }
        return err;
      }

      final data = (body['data'] as Map?)?.cast<String, dynamic>() ?? {};
      final token = (data['token'] ?? '').toString();
      final vendor = (data['vendor'] as Map?)?.cast<String, dynamic>() ?? {};
      final vendorId = (vendor['id'] ?? '').toString();
      final adminId = (vendor['admin_id'] ?? vendor['adminId'] ?? '').toString();

      if (token.isEmpty || vendorId.isEmpty || adminId.isEmpty) {
        return const ApiError(code: 'INTERNAL_ERROR', message: 'Respuesta inválida del servidor');
      }

      final s = Session(token: token, role: 'vendor', adminId: adminId, vendorId: vendorId);
      SessionStore.set(s);
      await sessionRepo.save(s);

      _location?.stop();
      _location = LocationController(api: api, vendorId: vendorId);
      await _location?.start();

      state = AuthState(status: AuthStatus.vendor, session: s);
      return null;
    } catch (_) {
      return const ApiError(code: 'INTERNAL_ERROR', message: 'No se pudo conectar al backend');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _location?.stop();
    super.dispose();
  }
}
