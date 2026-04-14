import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../api/api_client.dart';
import '../services/socket_service.dart';

enum AuthStatus { loading, authed, unauthed }

class AuthState {
  final AuthStatus status;
  final Map<String, dynamic>? user;
  final String? error;
  const AuthState({this.status = AuthStatus.loading, this.user, this.error});
  AuthState copyWith({AuthStatus? status, Map<String, dynamic>? user, String? error}) =>
      AuthState(status: status ?? this.status, user: user ?? this.user, error: error);
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(const AuthState()) { _init(); }

  Future<void> _init() async {
    final token = Hive.box('auth').get('access_token');
    if (token == null) { state = state.copyWith(status: AuthStatus.unauthed); return; }
    try {
      final user = await ApiClient.instance.getMe();
      state = AuthState(status: AuthStatus.authed, user: user);
      SocketService.instance.connect();
    } catch (_) {
      await Hive.box('auth').clear();
      state = state.copyWith(status: AuthStatus.unauthed);
    }
  }

  Future<void> login(String login, String password) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final data = await ApiClient.instance.login(login: login, password: password);
      state = AuthState(status: AuthStatus.authed, user: Map<String, dynamic>.from(data['user']));
      SocketService.instance.connect();
    } catch (e) {
      state = state.copyWith(status: AuthStatus.unauthed, error: _err(e));
    }
  }

  Future<void> register(String name, String password, {String? phone, String? email, String? username}) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final data = await ApiClient.instance.register(name: name, password: password, phone: phone, email: email, username: username);
      state = AuthState(status: AuthStatus.authed, user: Map<String, dynamic>.from(data['user']));
      SocketService.instance.connect();
    } catch (e) {
      state = state.copyWith(status: AuthStatus.unauthed, error: _err(e));
    }
  }

  Future<void> logout() async {
    await ApiClient.instance.logout();
    SocketService.instance.disconnect();
    state = const AuthState(status: AuthStatus.unauthed);
  }

  String _err(dynamic e) {
    final s = e.toString();
    final m = RegExp(r'"error":"([^"]+)"').firstMatch(s);
    return m?.group(1) ?? s.replaceAll('Exception: ', '');
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) => AuthNotifier());
final meProvider = Provider<Map<String, dynamic>?>((ref) => ref.watch(authProvider).user);
