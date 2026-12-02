import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app/core/theme/app_theme.dart';
import 'app/routes/app_pages.dart';

void main() => runApp(const StickerApp());

class StickerApp extends StatelessWidget {
  const StickerApp({super.key});
  @override
  Widget build(BuildContext context) => GetMaterialApp(
    title: 'TaSticker', debugShowCheckedModeBanner: false,
    theme: AppTheme.light, initialRoute: AppPages.initial, getPages: AppPages.routes,
  );
}
