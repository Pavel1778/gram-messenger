import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';

// ── ТВОИ ДАННЫЕ УЖЕ ВШИТЫ ─────────────────────────────────
// После деплоя на Render замени gram-server на реальное имя сервиса
const String kBaseUrl  = 'https://gram-server.onrender.com';
const String kTurnHost = 'gram-server.onrender.com';

class ApiClient {
  static ApiClient? _instance;
  static ApiClient get instance => _instance ??= ApiClient._();

  late final Dio _dio;
  bool _refreshing = false;
  bool _wakingUp   = false;

  ApiClient._() {
    _dio = Dio(BaseOptions(
      baseUrl: '$kBaseUrl/api',
      connectTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout:    const Duration(seconds: 30),
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (opts, handler) {
        final token = _box.get('access_token');
        if (token != null) opts.headers['Authorization'] = 'Bearer $token';
        handler.next(opts);
      },
      onError: (err, handler) async {
        // Render спит — будим и повторяем
        if ((err.type == DioExceptionType.connectionTimeout ||
             err.type == DioExceptionType.receiveTimeout) && !_wakingUp) {
          _wakingUp = true;
          await _wake();
          _wakingUp = false;
          try { handler.resolve(await _dio.fetch(err.requestOptions)); return; } catch (_) {}
        }
        // 401 — обновляем токен
        if (err.response?.statusCode == 401 &&
            err.response?.data?['code'] == 'TOKEN_EXPIRED' && !_refreshing) {
          _refreshing = true;
          try {
            await _doRefresh();
            final opts = err.requestOptions;
            opts.headers['Authorization'] = 'Bearer ${_box.get('access_token')}';
            handler.resolve(await _dio.fetch(opts));
          } catch (_) {
            await _box.clear();
            handler.next(err);
          } finally { _refreshing = false; }
          return;
        }
        handler.next(err);
      },
    ));
  }

  Box get _box => Hive.box('auth');

  Future<void> _wake() async {
    for (int i = 0; i < 12; i++) {
      try {
        await Dio().get('$kBaseUrl/health',
          options: Options(receiveTimeout: const Duration(seconds: 8)));
        return;
      } catch (_) { await Future.delayed(const Duration(seconds: 5)); }
    }
  }

  Future<void> _doRefresh() async {
    final rt = _box.get('refresh_token');
    if (rt == null) throw Exception('no refresh token');
    final resp = await Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 60),
    )).post('$kBaseUrl/api/auth/refresh', data: {'refresh_token': rt});
    await _box.put('access_token', resp.data['access_token']);
    await _box.put('refresh_token', resp.data['refresh_token']);
  }

  Future<void> _save(Map<String, dynamic> data) async {
    await _box.put('access_token', data['access_token']);
    await _box.put('refresh_token', data['refresh_token']);
    if (data['user'] != null) await _box.put('user', data['user']);
  }

  // ── AUTH ──────────────────────────────────────────────────
  Future<Map<String, dynamic>> register({required String name, required String password,
      String? phone, String? email, String? username}) async {
    final r = await _dio.post('/auth/register',
        data: {'name': name, 'password': password, 'phone': phone, 'email': email, 'username': username});
    await _save(r.data); return r.data;
  }

  Future<Map<String, dynamic>> login({required String login, required String password}) async {
    final r = await _dio.post('/auth/login', data: {'login': login, 'password': password});
    await _save(r.data); return r.data;
  }

  Future<void> logout() async {
    try { await _dio.post('/auth/logout', data: {'refresh_token': _box.get('refresh_token')}); } catch (_) {}
    await _box.clear();
  }

  // ── USERS ─────────────────────────────────────────────────
  Future<Map<String, dynamic>> getMe() async {
    final r = await _dio.get('/users/me'); return Map<String, dynamic>.from(r.data['user']);
  }
  Future<Map<String, dynamic>> updateProfile({String? name, String? bio, String? username}) async {
    final r = await _dio.patch('/users/me', data: {'name': name, 'bio': bio, 'username': username});
    return Map<String, dynamic>.from(r.data['user']);
  }
  Future<List> searchUsers(String q) async {
    final r = await _dio.get('/users/search', queryParameters: {'q': q}); return r.data['users'];
  }
  Future<Map<String, dynamic>> getUserById(String id) async {
    final r = await _dio.get('/users/$id'); return Map<String, dynamic>.from(r.data['user']);
  }

  // ── CHATS ─────────────────────────────────────────────────
  Future<List> getChats() async { final r = await _dio.get('/chats'); return r.data['chats']; }
  Future<Map<String, dynamic>> getOrCreatePrivate(String uid) async {
    final r = await _dio.post('/chats/private', data: {'targetUserId': uid});
    return Map<String, dynamic>.from(r.data['chat']);
  }
  Future<Map<String, dynamic>> createGroup({required String name, String? description, List<String>? memberIds}) async {
    final r = await _dio.post('/chats/group', data: {'name': name, 'description': description, 'memberIds': memberIds ?? []});
    return Map<String, dynamic>.from(r.data['chat']);
  }
  Future<Map<String, dynamic>> createChannel({required String name, String? description}) async {
    final r = await _dio.post('/chats/channel', data: {'name': name, 'description': description});
    return Map<String, dynamic>.from(r.data['chat']);
  }
  Future<void> leaveChat(String chatId) async => _dio.delete('/chats/$chatId/leave');

  // ── MESSAGES ──────────────────────────────────────────────
  Future<List> getMessages(String chatId, {int limit = 50, String? before}) async {
    final r = await _dio.get('/messages/$chatId',
        queryParameters: {'limit': limit, if (before != null) 'before': before});
    return r.data['messages'];
  }

  // ── FILES ─────────────────────────────────────────────────
  Future<Map<String, dynamic>> uploadFile(String filePath) async {
    final fd = FormData.fromMap({'file': await MultipartFile.fromFile(filePath)});
    final r = await _dio.post('/files/upload', data: fd,
        options: Options(sendTimeout: const Duration(seconds: 120), receiveTimeout: const Duration(seconds: 120)));
    return Map<String, dynamic>.from(r.data['file']);
  }
  Future<String> uploadAvatar(String filePath) async {
    final fd = FormData.fromMap({'avatar': await MultipartFile.fromFile(filePath, filename: 'avatar.jpg')});
    final r = await _dio.post('/files/avatar', data: fd);
    return r.data['avatarUrl'];
  }

  // ── CONTACTS ──────────────────────────────────────────────
  Future<List> getContacts() async { final r = await _dio.get('/contacts'); return r.data['contacts']; }
  Future<void> addContact(String id) async => _dio.post('/contacts', data: {'contactId': id});

  // ── TURN ──────────────────────────────────────────────────
  Future<Map<String, dynamic>> getTurnCredentials() async {
    final r = await _dio.get('/turn/credentials'); return Map<String, dynamic>.from(r.data);
  }

  static String mediaUrl(String path) => path.startsWith('http') ? path : '$kBaseUrl$path';
}
