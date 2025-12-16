import 'package:dio/dio.dart';
import '../../config/app_config.dart';
import '../app_bus.dart';
import '../auth/session_store.dart';
import 'api_error.dart';

class ApiClient {
  final Dio dio;

  ApiClient(this.dio) {
    dio.options = BaseOptions(
      baseUrl: AppConfig.api,
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 12),
      sendTimeout: const Duration(seconds: 12),
      headers: {'Content-Type': 'application/json'},
    );

    dio.interceptors.add(LogInterceptor(
      request: true,
      requestHeader: true,
      requestBody: true,
      responseHeader: false,
      responseBody: true,
      error: true,
      logPrint: (o) => print(o),
    ));

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final s = SessionStore.session;
          if (s != null && s.token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer ${s.token}';
          }
          handler.next(options);
        },
        onError: (e, handler) {
          final status = e.response?.statusCode;
          final data = e.response?.data;
          final apiErr = ApiError.fromResponse(data, status: status);

          if (status == 401) {
            AppBus.emit(UnauthorizedEvent());
          }

          if (status == 403 && (isSubscriptionExpired(apiErr) || isDeviceMismatch(apiErr))) {
            AppBus.emit(BlockingAuthEvent(code: apiErr.code, message: apiErr.message));
          }

          handler.next(e);
        },
      ),
    );

    print('✅ ApiClient baseUrl = ${dio.options.baseUrl}');
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  ApiError? extractError(Map<String, dynamic> body, {int? status}) {
    final ok = body['ok'];
    if (ok == true) return null;
    return ApiError.fromResponse(body, status: status);
  }

  List<dynamic> _extractItems(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is List) return data;
    if (data is Map) {
      final m = data.cast<String, dynamic>();
      final items = m['items'];
      if (items is List) return items;
    }
    final items = body['items'];
    if (items is List) return items;
    return const [];
  }

  // Health
  Future<Map<String, dynamic>> health() async {
    final r = await dio.get('/health');
    return _asMap(r.data);
  }

  // AUTH
  Future<Map<String, dynamic>> loginAdmin({
    required String email,
    required String password,
  }) async {
    final r = await dio.post('/auth/admin/login', data: {
      'email': email,
      'password': password,
    });
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> loginVendor({
    required String email,
    required String password,
    required String deviceId,
  }) async {
    final r = await dio.post('/auth/vendor/login', data: {
      'email': email,
      'password': password,
      'deviceId': deviceId,
    });
    return _asMap(r.data);
  }

  // ADMIN: VENDORS
  Future<List<dynamic>> getAdminVendors(String adminId) async {
    final r = await dio.get('/admins/$adminId/vendors');
    return _extractItems(_asMap(r.data));
  }

  Future<Map<String, dynamic>> createVendor(String adminId, Map<String, dynamic> payload) async {
    final r = await dio.post('/admins/$adminId/vendors', data: payload);
    return _asMap(r.data);
  }

  Future<void> resetVendorDevice(String vendorId) async {
    await dio.post('/vendors/$vendorId/reset-device');
  }

  Future<void> forceLogoutVendor(String vendorId) async {
    await dio.post('/vendors/$vendorId/force-logout');
  }

  // ADMIN: CLIENTS
  Future<List<dynamic>> getAdminClients(
    String adminId, {
    String? q,
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final qp = <String, dynamic>{
      'limit': limit,
      'offset': offset,
    };
    if (q != null && q.trim().isNotEmpty) qp['q'] = q.trim();
    if (status != null && status.isNotEmpty) qp['status'] = status;

    final r = await dio.get('/admins/$adminId/clients', queryParameters: qp);
    return _extractItems(_asMap(r.data));
  }

  Future<Map<String, dynamic>> createAdminClient(String adminId, Map<String, dynamic> payload) async {
    final r = await dio.post('/admins/$adminId/clients', data: payload);
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> updateClient(String clientId, Map<String, dynamic> payload) async {
    final r = await dio.put('/clients/$clientId', data: payload);
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> deleteClient(String clientId) async {
    final r = await dio.delete('/clients/$clientId');
    return _asMap(r.data);
  }

  // ✅ ADMIN: ROUTES
  Future<List<dynamic>> getAdminRoutes(
    String adminId, {
    String? q,
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final qp = <String, dynamic>{'limit': limit, 'offset': offset};
    if (q != null && q.trim().isNotEmpty) qp['q'] = q.trim();
    if (status != null && status.isNotEmpty) qp['status'] = status;

    final r = await dio.get('/admins/$adminId/routes', queryParameters: qp);
    return _extractItems(_asMap(r.data));
  }

  Future<Map<String, dynamic>> createRoute(String adminId, Map<String, dynamic> payload) async {
    final r = await dio.post('/admins/$adminId/routes', data: payload);
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> updateRoute(String routeId, Map<String, dynamic> payload) async {
    final r = await dio.put('/routes/$routeId', data: payload);
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> deleteRoute(String routeId) async {
    final r = await dio.delete('/routes/$routeId');
    return _asMap(r.data);
  }

  Future<List<dynamic>> getRouteClients(String routeId) async {
    final r = await dio.get('/routes/$routeId/clients');
    return _extractItems(_asMap(r.data));
  }

  Future<Map<String, dynamic>> setRouteClients(String routeId, List<Map<String, dynamic>> clients) async {
    final r = await dio.post('/routes/$routeId/clients', data: {'clients': clients});
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> reorderRouteClients(String routeId, List<Map<String, dynamic>> items) async {
    final r = await dio.put('/routes/$routeId/clients/reorder', data: {'items': items});
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> assignRoute(String routeId, Map<String, dynamic> payload) async {
    final r = await dio.post('/routes/$routeId/assign', data: payload);
    return _asMap(r.data);
  }

  // ✅ VENDOR: route-day devuelve OBJETO {date, assignment, clients}
  Future<Map<String, dynamic>> getVendorRouteDay(String vendorId, String dateYYYYMMDD) async {
    final r = await dio.get('/vendors/$vendorId/route-day', queryParameters: {'date': dateYYYYMMDD});
    return _asMap(r.data);
  }

  Future<Map<String, dynamic>> getVendorCashSummary(String vendorId) async {
    final r = await dio.get('/vendors/$vendorId/cash/summary');
    return _asMap(r.data);
  }

  Future<void> postVendorLocation(String vendorId, Map<String, dynamic> payload) async {
    await dio.post('/vendors/$vendorId/location', data: payload);
  }
}
