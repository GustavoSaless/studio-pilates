/// Configuração vinda de --dart-define (nunca deixar chaves secretas no código).
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const studioName =
      String.fromEnvironment('STUDIO_NAME', defaultValue: 'Studio Pilates');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
