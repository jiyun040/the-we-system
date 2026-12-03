abstract final class AppEnv {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://the-we-erp.cloud/api/v1',
  );
}
