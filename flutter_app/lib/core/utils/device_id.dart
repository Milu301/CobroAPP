import 'dart:convert';
import 'dart:io';

import 'package:android_id/android_id.dart';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';

class DeviceId {
  static String _sha256(String input) {
    final bytes = utf8.encode(input);
    return sha256.convert(bytes).toString();
  }

  static Future<String> getStableId() async {
    final info = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      // ✅ Recomendado: ANDROID_ID (Settings.Secure.ANDROID_ID)
      try {
        const androidIdPlugin = AndroidId();
        final androidId = await androidIdPlugin.getId();
        if (androidId != null && androidId.trim().isNotEmpty) {
          return androidId.trim();
        }
      } catch (_) {
        // si falla, cae al fallback
      }

      // Fallback: hash de fingerprint + modelo (no perfecto, pero evita romper login)
      final a = await info.androidInfo;
      final raw = [
        a.fingerprint,
        a.manufacturer,
        a.model,
        a.hardware,
        a.brand,
        a.device,
      ].whereType<String>().join('|');

      return _sha256(raw.isEmpty ? 'unknown_android' : raw);
    }

    if (Platform.isIOS) {
      final i = await info.iosInfo;
      final id = i.identifierForVendor;
      if (id != null && id.trim().isNotEmpty) return id.trim();
      return 'unknown_ios';
    }

    return 'unknown_device';
  }
}
