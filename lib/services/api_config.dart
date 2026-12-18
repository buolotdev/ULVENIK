/// Runtime backend API configuration shared across Mobile, Desktop, and Web builds.
/// Override at build/run time with:
///   flutter run --dart-define=ULVENIK_API_URL=https://api.ulvenik.com/api/v1
class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'ULVENIK_API_URL',
    defaultValue: 'https://ulvenik-api.onrender.com/api/v1',
  );

  /// Accommodates Render Free tier cold starts (~50s wake-up after idle).
  static const Duration requestTimeout = Duration(seconds: 60);
}
