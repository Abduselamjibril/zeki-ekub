import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppConfig {
  const AppConfig({required this.baseUrl, this.appTitle = 'Zeki Ekub'});

  final String baseUrl;
  final String appTitle;

  factory AppConfig.fromEnvironment() {
    const definedUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'https://ekub.elfignbar.com/api/v1',
    );
    return const AppConfig(baseUrl: definedUrl);
  }
}

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});
