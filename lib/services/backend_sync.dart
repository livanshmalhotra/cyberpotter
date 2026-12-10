import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/institute.dart';
import '../state/app_state.dart';
import 'api_client.dart';
import 'otp_gateway.dart';

/// Keeps the server's copy of the profile in step with the app.
///
/// Screens keep changing [AppState] exactly as before; this watches it and
/// sends only what changed (`PATCH /v1/me`, `PUT /v1/me/institute`), so
/// setup answers, Senior Safety Mode and text size follow the user to a new
/// phone. Signing out ends the session on the server too.
class BackendSync {
  BackendSync(this.api, this.state) {
    _wasSignedIn = state.isSignedIn;
    _synced = _fields();
    _syncedInstitute = state.institute;
    state.addListener(_onChange);
  }

  final ApiClient api;
  final AppState state;
  late bool _wasSignedIn;
  late Map<String, Object?> _synced;
  Institute? _syncedInstitute;
  Timer? _debounce;
  Future<void> _pending = Future.value();

  /// Registers this phone (guests too) so urgent alerts can reach it later.
  Future<void> registerDevice() async {
    try {
      final id = await api.deviceId;
      final body = await api.post('/v1/devices', {
        if (id != null) 'deviceId': id,
        'platform': kIsWeb ? 'web' : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android'),
        'appVersion': '1.0.0',
      });
      await api.setDeviceId(body['deviceId'] as String);
    } on ApiException catch (e) {
      debugPrint('Device registration failed: ${e.code}');
    }
  }

  /// After a server sign-in: what the server holds is now the baseline.
  void startFrom(RemoteProfile p) {
    _synced = {
      'name': p.name,
      'userType': p.userType?.name,
      'ageBand': p.ageBand?.name,
      'language': p.language,
      'notifFrequency': p.notifications?.name,
      'seniorMode': p.seniorMode,
      'textScale': p.textScale,
      'avatar': null,
      'avatarColor': 0,
    };
    _syncedInstitute = p.institute;
    _wasSignedIn = true;
  }

  Map<String, Object?> _fields() => {
        'name': state.name,
        'userType': state.userType?.name,
        'ageBand': state.ageBand?.name,
        'language': state.language,
        'notifFrequency': state.notifications.name,
        'seniorMode': state.seniorMode,
        'textScale': state.textScale,
        'avatar': state.avatar,
        'avatarColor': state.avatarColor,
      };

  void _onChange() {
    if (!state.isSignedIn) {
      if (_wasSignedIn) {
        _wasSignedIn = false;
        _debounce?.cancel();
        _pending = _pending.then((_) => _signOut());
      }
      return;
    }
    _wasSignedIn = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _pending = _pending.then((_) => _push()));
  }

  /// Waits for changes still being sent (used before deleting the account).
  Future<void> flush() async {
    _debounce?.cancel();
    if (state.isSignedIn) _pending = _pending.then((_) => _push());
    await _pending;
  }

  Future<void> _push() async {
    if (!await api.hasSession) return;
    try {
      final now = _fields();
      final changed = {
        for (final e in now.entries)
          if (e.value != null && _synced[e.key] != e.value) e.key: e.value,
      };
      if (changed.isNotEmpty) {
        await api.patch('/v1/me', changed);
        _synced = {..._synced, ...changed};
      }
      final inst = state.institute;
      if (inst != null && inst != _syncedInstitute) {
        await _putInstitute(inst);
        _syncedInstitute = inst;
      }
    } on ApiException catch (e) {
      // Kept on the phone; sent again with the next change.
      debugPrint('Profile sync failed: ${e.code} ${e.message}');
    }
  }

  Future<void> _putInstitute(Institute inst) async {
    final typed = {
      'category': inst.category.name,
      'name': inst.name,
      if (inst.city != null && inst.city!.isNotEmpty) 'city': inst.city,
    };
    if (inst.placeId == null || inst.custom) {
      await api.put('/v1/me/institute', typed);
      return;
    }
    try {
      await api.put('/v1/me/institute', {'category': inst.category.name, 'placeId': inst.placeId});
    } on ApiException catch (e) {
      // e.g. picked while offline from the built-in list: save the name instead.
      if (e.code != 'SUGGESTION_EXPIRED') rethrow;
      await api.put('/v1/me/institute', typed);
    }
  }

  Future<void> _signOut() async {
    if (!await api.hasSession) return;
    try {
      await api.post('/v1/auth/logout');
    } on ApiException {
      // Signed out on the phone either way; the server session expires by itself.
    }
    await api.clearTokens();
  }

  /// Deletes the account on the server. Throws [ApiException] if that fails,
  /// so the app doesn't pretend the data is gone.
  Future<void> deleteAccount() async {
    _debounce?.cancel();
    if (await api.hasSession) await api.delete('/v1/me');
    await api.clearTokens();
  }

  void dispose() {
    _debounce?.cancel();
    state.removeListener(_onChange);
  }
}
