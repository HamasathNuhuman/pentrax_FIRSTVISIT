class AppConstants {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static String get apiV1 => '$apiBaseUrl/api/v1';

  static String get wsBaseUrl {
    if (apiBaseUrl.startsWith('https://')) {
      return apiBaseUrl.replaceFirst('https://', 'wss://');
    }
    return apiBaseUrl.replaceFirst('http://', 'ws://');
  }

  static const String independentPlatformDisclaimer =
      'CivicEase is an independent citizen assistance platform for Sri Lanka. '
      'All services, service centres, appointments, and digital queues are illustrative and simulated. '
      'Always verify official requirements through relevant official government sources.';

  static const String ocrDisclaimer =
      'Preliminary OCR check only. CivicEase OCR does NOT verify official authenticity, '
      'government stamps, or legal validity of any document.';

  static const List<String> sriLankaDistricts = [
    'Colombo',
    'Gampaha',
    'Kalutara',
    'Kandy',
    'Matale',
    'Nuwara Eliya',
    'Galle',
    'Matara',
    'Hambantota',
    'Jaffna',
    'Kilinochchi',
    'Mannar',
    'Vavuniya',
    'Mullaitivu',
    'Batticaloa',
    'Ampara',
    'Trincomalee',
    'Kurunegala',
    'Puttalam',
    'Anuradhapura',
    'Polonnaruwa',
    'Badulla',
    'Moneragala',
    'Ratnapura',
    'Kegalle',
  ];

  static const Map<String, String> languageLabels = {
    'en': 'English',
    'si': 'සිංහල',
    'ta': 'தமிழ்',
  };
}
