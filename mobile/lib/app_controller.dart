import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'warranty_api.dart';

const _sessionKey = 'tommy_ariko_client_session';
const _bootstrapTimeout = Duration(seconds: 8);

final apiProvider = Provider<WarrantyApi>((ref) {
  return WarrantyApi(
    baseUrl: const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000'),
  );
});

final appControllerProvider = StateNotifierProvider<AppController, TommyAppState>((ref) {
  return AppController(ref);
});

class TommyAppState {
  const TommyAppState({
    this.session,
    this.warranties = const [],
    this.isBooting = true,
    this.isLoadingWarranties = false,
    this.warrantiesError,
  });

  final AuthSession? session;
  final List<WarrantyItem> warranties;
  final bool isBooting;
  final bool isLoadingWarranties;
  final String? warrantiesError;

  TommyAppState copyWith({
    Object? session = _unset,
    Object? warranties = _unset,
    bool? isBooting,
    bool? isLoadingWarranties,
    Object? warrantiesError = _unset,
  }) {
    return TommyAppState(
      session: identical(session, _unset) ? this.session : session as AuthSession?,
      warranties: identical(warranties, _unset) ? this.warranties : warranties as List<WarrantyItem>,
      isBooting: isBooting ?? this.isBooting,
      isLoadingWarranties: isLoadingWarranties ?? this.isLoadingWarranties,
      warrantiesError: identical(warrantiesError, _unset) ? this.warrantiesError : warrantiesError as String?,
    );
  }
}

const _unset = Object();

class AppController extends StateNotifier<TommyAppState> {
  AppController(this.ref) : super(const TommyAppState());

  final Ref ref;

  WarrantyApi get api => ref.read(apiProvider);

  Future<void> bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(_bootstrapTimeout);
      final raw = prefs.getString(_sessionKey);
      if (raw == null) {
        state = state.copyWith(isBooting: false);
        return;
      }

      try {
        final restored = AuthSession.fromLocalJson(jsonDecode(raw) as Map<String, dynamic>);
        api.authToken = restored.accessToken;
        final freshUser = await api.getMe().timeout(_bootstrapTimeout);
        final session = AuthSession(accessToken: restored.accessToken, user: freshUser);
        state = state.copyWith(session: session, isBooting: false, warrantiesError: null);
        await _saveSession(session);
        await loadWarranties();
      } catch (_) {
        await prefs.remove(_sessionKey);
        api.authToken = null;
        state = state.copyWith(session: null, isBooting: false, warranties: const <WarrantyItem>[], warrantiesError: null);
      }
    } catch (_) {
      state = state.copyWith(isBooting: false);
    }
  }

  Future<void> handleAuthenticated(AuthSession nextSession) async {
    api.authToken = nextSession.accessToken;
    await _saveSession(nextSession);
    state = state.copyWith(
      session: nextSession,
      warranties: const <WarrantyItem>[],
      warrantiesError: null,
    );
    await loadWarranties();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    api.authToken = null;
    state = state.copyWith(session: null, warranties: const <WarrantyItem>[], warrantiesError: null);
  }

  Future<void> loadWarranties() async {
    if (state.session == null) return;
    state = state.copyWith(isLoadingWarranties: true, warrantiesError: null);
    try {
      final items = await api.getMyWarranties();
      state = state.copyWith(warranties: items, isLoadingWarranties: false);
    } catch (_) {
      state = state.copyWith(
        isLoadingWarranties: false,
        warrantiesError: 'Не удалось обновить список. Проверьте подключение к серверу.',
      );
    }
  }

  Future<void> _saveSession(AuthSession value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(value.toLocalJson()));
  }
}
