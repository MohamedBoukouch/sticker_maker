import 'package:flutter/material.dart';
import 'dart:async';
import 'package:get/get.dart';
import 'ads/ads_manager.dart' as ads;
import 'app/core/theme/app_theme.dart';
import 'app/routes/app_pages.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Ad initialization must never prevent the app from opening.
  unawaited(ads.AdsManager.initialize().catchError((Object error) {
    debugPrint('[ADS] Initialization failed: $error');
  }));
  runApp(const StickerApp());
}

class StickerApp extends StatelessWidget {
  const StickerApp({super.key});
  @override
  Widget build(BuildContext context) => GetMaterialApp(
    title: 'TaSticker', debugShowCheckedModeBanner: false,
    theme: AppTheme.light, initialRoute: AppPages.initial, getPages: AppPages.routes,
  );
}
