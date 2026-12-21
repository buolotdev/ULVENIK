import 'package:shared_preferences/shared_preferences.dart';
import '../screens/home_widgets.dart';
import '../screens/notifications_inbox_screen.dart';
import '../screens/session_templates_new.dart';
import '../screens/training_screen.dart';
import '../services/sync_engine.dart';
import 'app_settings.dart';
import 'dogs_store.dart';
import 'goals_store.dart';
import 'health_store.dart';
import 'item_library.dart';
import 'media_store.dart';
import 'persist.dart';
import 'sc_store.dart';
import 'skill_library.dart';
import 'sport_store.dart';
import 'timeline_store.dart';
import 'trainer_store.dart';

/// Keeps each account's records apart on a shared device.
///
/// The stores always read the plain keys, which belong to the account named in
/// [_ownerKey]. When a different account signs in, those keys are parked under
/// `acct/<id>/` and the new account's parked keys are put back. Nothing is
/// ever thrown away.
class AccountData {
  AccountData._();

  static const _ownerKey = 'data.owner';
  static const _switchKey = 'data.switching';
  static const _parked = 'acct/';

  /// Settings of the device rather than of a person.
  static bool _isDeviceKey(String k) =>
      k.startsWith(_parked) ||
      k.startsWith('data.') ||
      k.startsWith('app.') ||
      k.startsWith('region.') ||
      k.startsWith('security.') ||
      k == 'launch.seenIntro' ||
      k == 'sync.allow_mobile_data.v1';

  /// Makes the records on the device be [userId]'s. Call before the new
  /// session's tokens are saved, so nothing can sync in between.
  static Future<void> switchTo(String userId) async {
    final p = await SharedPreferences.getInstance();
    await _finishSwitch(p);
    final owner = p.getString(_ownerKey);
    if (owner == userId) return;
    if (owner == null) {
      // Records made before accounts were kept apart go to whoever is first.
      await p.setString(_ownerKey, userId);
      return;
    }

    // A sync still running for the old account must not land in the new one.
    for (var i = 0; i < 600 && SyncEngine.instance.isRunning; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await Persist.flush();
    await _park(p, owner);
    await p.setString(_switchKey, userId);
    _resetStores(); // anything saved while emptying is replaced just below
    await Persist.flush();
    await _finishSwitch(p);
    await _loadStores();
  }

  static Future<void> _park(SharedPreferences p, String owner) async {
    final prefix = '$_parked$owner/';
    for (final k in p.getKeys().where((k) => k.startsWith(prefix)).toList()) {
      await p.remove(k);
    }
    for (final k in p.getKeys().where((k) => !_isDeviceKey(k)).toList()) {
      await _copy(p, k, '$prefix$k');
    }
  }

  /// Also completes a switch that was cut off, e.g. by the app being closed.
  static Future<void> _finishSwitch(SharedPreferences p) async {
    final to = p.getString(_switchKey);
    if (to == null) return;
    final prefix = '$_parked$to/';
    final parked = p.getKeys().where((k) => k.startsWith(prefix)).toList();
    if (p.getString(_ownerKey) != to) {
      for (final k in p.getKeys().where((k) => !_isDeviceKey(k)).toList()) {
        await p.remove(k);
      }
      for (final k in parked) {
        await _copy(p, k, k.substring(prefix.length));
      }
      await p.setString(_ownerKey, to);
    }
    await p.remove(_switchKey);
    for (final k in parked) {
      await p.remove(k);
    }
  }

  static Future<void> _copy(SharedPreferences p, String from, String to) async {
    switch (p.get(from)) {
      case final String v:
        await p.setString(to, v);
      case final bool v:
        await p.setBool(to, v);
      case final int v:
        await p.setInt(to, v);
      case final double v:
        await p.setDouble(to, v);
      case final List<Object?> v:
        await p.setStringList(to, v.cast<String>());
    }
  }

  static void _resetStores() {
    SyncEngine.instance.reset();
    DogsStore.instance.reset();
    GoalsStore.instance.reset();
    TrainingSessionStore.reset();
    SkillLibrary.reset();
    HealthStore.instance.reset();
    SCStore.instance.reset();
    SportStore.instance.reset();
    TimelineStore.instance.reset();
    MediaStore.instance.reset();
    ItemLibraryStore.instance.reset();
    TrainerStore.instance.reset();
    HomeWidgetsStore.instance.reset();
    TemplateStore.instance.reset();
    InboxState.instance.reset();
  }

  static Future<void> _loadStores() async {
    await AppSettings.instance.load();
    await ItemLibraryStore.instance.load();
    await TrainerStore.instance.load();
    await DogsStore.instance.load();
    await GoalsStore.instance.load();
    await TrainingSessionStore.load();
    await HealthStore.instance.load();
    await SCStore.instance.load();
    await SportStore.instance.load();
    await TimelineStore.instance.load();
    await HomeWidgetsStore.instance.load();
    await TemplateStore.instance.load();
    await InboxState.instance.load();
    await MediaStore.instance.load();
    await SyncEngine.instance.load();
  }

  /// At launch: finish an interrupted switch and record who owns what is there.
  static Future<void> prepare(String? signedInUserId) async {
    final p = await SharedPreferences.getInstance();
    await _finishSwitch(p);
    if (signedInUserId != null && p.getString(_ownerKey) == null) {
      await p.setString(_ownerKey, signedInUserId);
    }
  }
}
