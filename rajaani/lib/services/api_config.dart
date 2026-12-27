import 'dart:io';
import 'package:flutter/foundation.dart';

class ApiConfig {
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000';
    }

    if (Platform.isAndroid) {
      // Android Studio emulator
      return 'http://192.168.100.15:8000';

      // For LDPlayer or physical Android:
      // return '';
    }

    if (Platform.isIOS) {
      return 'http://192.168.100.15:8000';
    }

    return 'http://192.168.100.15:8000';
  }
}
