import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppConfig {
  const AppConfig({required this.baseUrl, this.appTitle = 'Zeki Ekub'});

  final String baseUrl;
  final String appTitle;

  factory AppConfig.fromEnvironment() {
    const definedUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000/api/v1',
    );
    return const AppConfig(baseUrl: definedUrl);
  }
}

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});
