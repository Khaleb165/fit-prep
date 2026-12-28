import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../model/checklist_item.dart';
import '../../model/reminder_settings.dart';
import '../../model/workout_plan.dart';
import 'credential_store.dart';

class HiveStorage {
  HiveStorage._();

  static final HiveStorage instance = HiveStorage._();
  final ValueNotifier<int> sessionRevision = ValueNotifier<int>(0);
  CredentialStore _credentials = PlatformCredentialStore();
  String? _token;
  String? _refreshToken;
  Future<void> _credentialWrites = Future.value();

  static const String _settingsBoxName = 'settings_box';
  static const String _checklistBoxName = 'checklist_box';
  static const String _firstTimeKey = 'is_first_time';
  static const String _checklistItemsKey = 'checklist_items';
  static const String _reminderDraftKey = 'reminder_draft';
  static const String _workoutPlansKey = 'workout_plans';
  static const String _tokenKey = 'auth_token';
  static const String _usernameKey = 'username';
  static const String _passwordKey = 'password';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _emailKey = 'email';

  Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(_settingsBoxName);
    await Hive.openBox(_checklistBoxName);
    await initializeCredentials();
  }

  @visibleForTesting
  Future<void> initializeCredentials({CredentialStore? store}) async {
    _credentials = store ?? PlatformCredentialStore();
    _token = null;
    _refreshToken = null;
    await _credentialWrites;
    final hasLegacyCredentials = _settingsBox.containsKey(_tokenKey) ||
        _settingsBox.containsKey(_passwordKey);
    if (!getIsLoggedIn()) {
      await _settingsBox.delete(_tokenKey);
      await _settingsBox.delete(_passwordKey);
      if (hasLegacyCredentials) await _settingsBox.compact();
      await _credentials.delete();
      return;
    }
    final saved = await _credentials.read();
    if (saved != null) {
      final record = jsonDecode(saved) as Map<String, dynamic>;
      _token = record['token'] as String?;
      _refreshToken = record['refresh_token'] as String?;
      if (record.containsKey('password')) {
        final migrated =
            jsonEncode({'token': _token, 'refresh_token': _refreshToken});
        await _credentials.write(migrated);
        if (await _credentials.read() != migrated) {
          throw StateError('Could not remove legacy password.');
        }
      }
    } else {
      final legacyToken = _settingsBox.get(_tokenKey) as String?;
      if (legacyToken != null) {
        final record =
            jsonEncode({'token': legacyToken, 'refresh_token': null});
        await _credentials.write(record);
        if (await _credentials.read() != record) {
          throw StateError('Could not securely migrate credentials.');
        }
        _token = legacyToken;
      }
    }
    await _settingsBox.delete(_tokenKey);
    await _settingsBox.delete(_passwordKey);
    // Hive is append-only until compaction; remove old plaintext records too.
    if (hasLegacyCredentials) await _settingsBox.compact();
  }

  Future<void> _writeCredentials(String? token, String? refreshToken,
      {int? expectedRevision}) {
    final work = _credentialWrites.then((_) async {
      if (expectedRevision != null &&
          expectedRevision != sessionRevision.value) {
        throw StateError('Session changed.');
      }
      await _credentials
          .write(jsonEncode({'token': token, 'refresh_token': refreshToken}));
      if (expectedRevision != null &&
          expectedRevision != sessionRevision.value) {
        throw StateError('Session changed.');
      }
      _token = token;
      _refreshToken = refreshToken;
    });
    _credentialWrites =
        work.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return work;
  }

  Box get _settingsBox => Hive.box(_settingsBoxName);
  Box get _checklistBox => Hive.box(_checklistBoxName);

  String? getPlanOwnerKey() {
    if (!getIsLoggedIn()) return null;
    var userId = _settingsBox.get('user_id') as String?;
    // Existing sessions predate saved profile IDs. The token identifies the
    // cache owner only; the server still authenticates every request.
    if (userId == null) {
      try {
        final payload = getToken()!.split('.')[1];
        userId = (jsonDecode(utf8.decode(base64Url.decode(
          base64Url.normalize(payload),
        ))) as Map)['sub']
            ?.toString();
      } catch (_) {
        return null;
      }
    }
    if (userId == null || userId.isEmpty) return null;
    final environment =
        (dotenv.env['API_URL'] ?? '').replaceFirst(RegExp(r'/+$'), '');
    return jsonEncode([environment, userId]);
  }

  String getUserTimezone() =>
      _settingsBox.get('user_timezone') as String? ?? 'UTC';

  bool get hasUserProfile => _settingsBox.get('user_id') is String;

  Future<void> saveUserProfile(Map<String, dynamic> user) async {
    await _settingsBox.putAll({
      'user_id': user['id']?.toString(),
      'user_timezone': user['timezone']?.toString() ?? 'UTC',
    });
  }

  void notifySessionChanged() => sessionRevision.value++;

  Map<dynamic, dynamic>? getPlanSyncState(String owner) {
    final value = _checklistBox.get('plan_sync_v1:$owner');
    return value is Map ? Map<dynamic, dynamic>.from(value) : null;
  }

  Future<void> savePlanSyncState(String owner, Map<String, dynamic> state) =>
      _checklistBox.put('plan_sync_v1:$owner', state);

  bool getIsFirstTime() {
    return _settingsBox.get(_firstTimeKey, defaultValue: true) as bool;
  }

  Future<void> setIsFirstTime(bool value) async {
    await _settingsBox.put(_firstTimeKey, value);
  }

  List<ChecklistItem> getChecklistItems() {
    final List<dynamic> rawItems = (_checklistBox.get(
      _checklistItemsKey,
      defaultValue: <dynamic>[],
    ) as List)
        .cast<dynamic>();

    return rawItems
        .map(
          (item) => ChecklistItem.fromMap(
            Map<dynamic, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<void> saveChecklistItems(List<ChecklistItem> items) async {
    final List<Map<String, dynamic>> serializedItems =
        items.map((item) => item.toMap()).toList();

    await _checklistBox.put(_checklistItemsKey, serializedItems);
  }

  ReminderSettings getReminderDraft() {
    final Map<dynamic, dynamic> rawDraft = Map<dynamic, dynamic>.from(
      _checklistBox.get(
        _reminderDraftKey,
        defaultValue: <dynamic, dynamic>{},
      ) as Map,
    );

    return ReminderSettings.fromMap(rawDraft);
  }

  Future<void> saveReminderDraft(ReminderSettings settings) async {
    await _checklistBox.put(_reminderDraftKey, settings.toMap());
  }

  List<WorkoutPlan> getWorkoutPlans() {
    final List<dynamic> rawPlans = (_checklistBox.get(
      _workoutPlansKey,
      defaultValue: <dynamic>[],
    ) as List)
        .cast<dynamic>();

    return rawPlans
        .map(
          (plan) => WorkoutPlan.fromMap(
            Map<dynamic, dynamic>.from(plan as Map),
          ),
        )
        .toList();
  }

  Future<void> saveWorkoutPlans(List<WorkoutPlan> plans) async {
    final List<Map<String, dynamic>> serializedPlans =
        plans.map((plan) => plan.toMap()).toList();

    await _checklistBox.put(_workoutPlansKey, serializedPlans);
  }

  Future<void> setTokenPair(String token, String refreshToken,
          {int? expectedRevision}) =>
      _writeCredentials(token, refreshToken,
          expectedRevision: expectedRevision);

  String? getToken() {
    return _token;
  }

  Future<void> setUsername(String username) async {
    await _settingsBox.put(_usernameKey, username);
  }

  String? getUsername() {
    return _settingsBox.get(_usernameKey) as String?;
  }

  String? getRefreshToken() => _refreshToken;

  Future<void> setIsLoggedIn(bool value) async {
    await _settingsBox.put(_isLoggedInKey, value);
  }

  bool getIsLoggedIn() {
    return _settingsBox.get(_isLoggedInKey, defaultValue: false) as bool;
  }

  Future<void> setEmail(String email) async {
    await _settingsBox.put(_emailKey, email);
  }

  String? getEmail() {
    return _settingsBox.get(_emailKey) as String?;
  }

  // clear all session-related data
  Future<void> clearSession() async {
    // Invalidate in-flight requests before any asynchronous credential writes.
    notifySessionChanged();
    _token = null;
    _refreshToken = null;
    await _settingsBox.put(_isLoggedInKey, false);
    notifySessionChanged();
    final hasLegacyCredentials = _settingsBox.containsKey(_tokenKey) ||
        _settingsBox.containsKey(_passwordKey);
    await _settingsBox.delete(_tokenKey);
    await _settingsBox.delete(_usernameKey);
    await _settingsBox.delete(_passwordKey);
    if (hasLegacyCredentials) await _settingsBox.compact();
    await _credentialWrites;
    await _credentials.delete();
    await _settingsBox.delete(_emailKey);
    await _settingsBox.delete('user_id');
    await _settingsBox.delete('user_timezone');
    await _settingsBox.put(_isLoggedInKey, false);
  }
}
