import 'package:flutter/foundation.dart';

class AppConfig {
  static String _normalize(String url) {
    final u = url.trim();
    if (u.endsWith('/')) return u.substring(0, u.length - 1);
    return u;
  }

  /// Orden de prioridad:
  /// 1) --dart-define=API_BASE_URL=...
  /// 2) default por plataforma
  static String get apiBaseUrl {
    const defined = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (defined.trim().isNotEmpty) return _normalize(defined);

    // Defaults inteligentes para dev local
    if (kIsWeb) return 'http://localhost:4000'; // Chrome en tu PC
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:4000'; // Android Emulator -> tu PC
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
        return 'http://localhost:4000';
      default:
        return 'http://localhost:4000';
    }
  }

  static String get apiBase => _normalize(apiBaseUrl);
  static String get api => '${apiBase}/api';

  static const Duration locationInterval = Duration(minutes: 3);
}
