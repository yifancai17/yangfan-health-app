import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite/sqflite.dart';
import 'app.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Web needs explicit factory; Android/iOS use sqflite's native plugin automatically
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  // Screen orientation (mobile only)
  if (!kIsWeb) {
    try {
      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    } catch (e) {
      debugPrint('[BOOT] Orientation error: $e');
    }
  }

  // Notifications (mobile only)
  if (!kIsWeb) {
    try {
      await NotificationService.instance.init();
      final granted = await NotificationService.instance.requestPermission();
      debugPrint('[BOOT] Notification init done, permission granted=$granted');
    } catch (e) {
      debugPrint('[BOOT] Notification init error: $e');
    }
  }

  FlutterError.onError = (details) {
    debugPrint('[FLUTTER ERROR] ${details.exceptionAsString()}');
    debugPrint('[FLUTTER ERROR STACK] ${details.stack}');
  };

  runZonedGuarded(
    () => runApp(const YangfanApp()),
    (error, stack) {
      debugPrint('[ZONE ERROR] $error');
      debugPrint('[ZONE STACK] $stack');
    },
  );
}
