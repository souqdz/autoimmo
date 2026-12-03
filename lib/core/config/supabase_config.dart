/// Valeurs injectées au lancement :
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_PUBLISHABLE_KEY=eyJ...
///
/// La clé "anon" est publique par conception (la sécurité repose sur les
/// politiques RLS). Ne mettez JAMAIS la clé "service_role" dans l'application.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}
