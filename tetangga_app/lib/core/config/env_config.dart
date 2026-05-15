/// Environment configuration for the Tetangga App.
///
/// Values are loaded from compile-time environment variables
/// using `--dart-define` or `--dart-define-from-file`.
class EnvConfig {
  const EnvConfig._();

  /// Supabase project URL
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://yttyoqmgxsjnhkdiyixb.supabase.co',
  );

  /// Supabase anonymous key (public, safe to embed in client)
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inl0dHlvcW1neHNqbmhrZGl5aXhiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgwNTkzNjYsImV4cCI6MjA5MzYzNTM2Nn0.7QcdkaK6CNkpgme_trighlz8g7z-etuCJeqP-BGmYLc',
  );

  /// Whether the app is running in development mode
  static const bool isDevelopment = String.fromEnvironment(
        'ENV',
        defaultValue: 'development',
      ) ==
      'development';

  /// Midtrans Client Key (public, safe to embed in client)
  static const String midtransClientKey = String.fromEnvironment(
    'MIDTRANS_CLIENT_KEY',
    defaultValue: 'Mid-client-hzU5Gd4K2xmQN9Mm',
  );

  /// Whether Midtrans is in production mode
  static const bool midtransIsProduction = String.fromEnvironment(
        'MIDTRANS_IS_PRODUCTION',
        defaultValue: 'false',
      ) ==
      'true';
}
