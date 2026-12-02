import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../../routes/app_pages.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});
  @override
  State<SplashView> createState() => _SplashViewState();
}
class _SplashViewState extends State<SplashView> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _timer = Timer(const Duration(milliseconds: 1500), () { if (mounted) Get.offAllNamed(AppRoutes.home); });
  }
  @override
  void dispose() { _timer?.cancel(); _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.white, body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    ScaleTransition(scale: _scale, child: Container(width: 110, height: 110, decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: const [BoxShadow(color: Color(0x337357F5), blurRadius: 24, offset: Offset(0, 10))]), child: ClipRRect(borderRadius: BorderRadius.circular(28), child: Image.asset('assets/logo.webp', fit: BoxFit.cover)))),
    const SizedBox(height: 20), const Text('TaSticke', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppTheme.ink, letterSpacing: -.6)),
    const SizedBox(height: 7), const Text('Express every moment', style: TextStyle(color: Color(0xFF898797), fontSize: 13)),
    const SizedBox(height: 34), const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppTheme.purple)),
  ])));
}
