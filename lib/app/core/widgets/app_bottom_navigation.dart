import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../theme/app_theme.dart';
import '../controllers/navigation_controller.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = Get.find<NavigationController>();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
        child: Obx(() {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFEDECF3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                _item(nav, 0, Icons.home_rounded, 'Home'),
                _item(nav, 1, Icons.add_rounded, 'Create', isCreate: true),
                _item(nav, 2, Icons.history_rounded, 'History'),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _item(NavigationController nav, int index, IconData icon, String label,
      {bool isCreate = false}) {
    final active = nav.selectedIndex.value == index;
    final inactive = const Color(0xFF777684);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => nav.goTo(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: isCreate ? 40 : 34,
                height: isCreate ? 40 : 34,
                decoration: BoxDecoration(
                  color: isCreate
                      ? AppTheme.purple
                      : (active ? const Color(0xFFEDE9FF) : Colors.transparent),
                  borderRadius: BorderRadius.circular(isCreate ? 14 : 12),
                ),
                child: Icon(
                  icon,
                  size: isCreate ? 23 : 20,
                  color: isCreate
                      ? Colors.white
                      : (active ? AppTheme.purple : inactive),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? AppTheme.purple : inactive,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}