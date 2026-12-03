/// Liens publics affichés dans l'application (facultatifs).
/// Définis via dart_defines.json (--dart-define-from-file).
class AppLinks {
  AppLinks._();

  static const String privacyPolicyUrl = String.fromEnvironment('PRIVACY_URL');
}
