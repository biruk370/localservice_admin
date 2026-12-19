class ApiConfig {
  ApiConfig._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  
  static const String _defaultBaseUrl ='https://localservice-ethiopia-backend.onrender.com/api/v1';

  static String get baseUrl =>
      _envBaseUrl.isNotEmpty ? _envBaseUrl : _defaultBaseUrl;
}