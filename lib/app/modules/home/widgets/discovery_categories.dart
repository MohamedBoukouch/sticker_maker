import "package:get/get.dart";
import 'package:flutter/material.dart';
import '../controllers/home_controller.dart';
import '../../../core/theme/app_theme.dart';

class DiscoveryCategories extends StatelessWidget {
  const DiscoveryCategories({super.key});
 
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<HomeController>();
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        itemCount: controller.categoryDiscoveries.length,
        itemBuilder: (context, index) {
          final item = controller.categoryDiscoveries[index];
          return SizedBox(
            width: 84,
            child: InkWell(
              borderRadius: BorderRadius.circular(44),
              onTap: () => controller.selectDiscovery(item.$1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipOval(
                    child: Image.network(
                      item.$2,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Color(0xFFECE9FF),
                        child: Icon(Icons.image_not_supported, color: AppTheme.purple),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.$1,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 8),
      ),
    );
  }
}
