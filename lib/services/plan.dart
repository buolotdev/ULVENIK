import 'auth_session_store.dart';

/// What the signed-in account has actually bought, as reported by the server.
class Plan {
  Plan._();
  static bool get trainer => AuthSessionStore.instance.hasEntitlement('TRAINER_PACK');
  static bool get sport => AuthSessionStore.instance.hasEntitlement('SPORT_PACK');
  static String get label => trainer && sport
      ? 'Complete'
      : trainer
          ? 'Core + Trainer'
          : sport
              ? 'Core + Sport'
              : 'Core';
}
