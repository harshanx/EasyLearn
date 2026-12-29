class ApiConfig {
  // Base URL for the backend API
  // Override at build/run time via --dart-define=API_BASE_URL=http://127.0.0.1:8000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static const String apiVersion = '/api/v1';

  // Operational endpoints
  static const String healthEndpoint = '/health';

  // Auth & User endpoints
  static const String authLoginEndpoint = '$apiVersion/auth/login';
  static const String authFirebaseEndpoint = '$apiVersion/auth/firebase';
  static const String authMeEndpoint = '$apiVersion/auth/me';
  static const String usersEndpoint = '$apiVersion/users';

  // Student endpoints
  static const String studentsEndpoint = '$apiVersion/students';

  // Screening endpoints
  static const String screeningsEndpoint = '$apiVersion/screenings';
  static const String predictEndpoint = '$screeningsEndpoint/predict';

  // Intervention endpoints
  static const String interventionsEndpoint = '$apiVersion/interventions';

  // Timeout duration in seconds
  static const int timeoutDuration = 30;
}
