import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/giphy_sticker_controller.dart';
import '../controllers/home_controller.dart';
import '../../../core/theme/app_theme.dart';

class CategoryTabs extends GetView<HomeController> {
  const CategoryTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final giphy = Get.find<GiphyStickerController>();

    Widget categoryRow(List<String> values) => SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: values.length,
        itemBuilder: (context, index) {
          final name = values[index];
          // Keep the Rx read inside the observer that builds this chip.
          // Reading it inside ListView.itemBuilder under one outer Obx is
          // outside that observer's synchronous build scope and triggers
          // GetX's "improper use" warning.
          return Obx(() {
            final active = giphy.selectedCategory.value == name;
            return InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => controller.selectCategory(name),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: active ? AppTheme.purple : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: active ? AppTheme.purple : const Color(0xFFE9E7F0),
                  ),
                ),
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : AppTheme.ink,
                  ),
                ),
              ),
            );
          });
        },
        separatorBuilder: (_, __) => const SizedBox(width: 7),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          categoryRow(GiphyStickerController.generalCategories),
        ],
      ),
    );
  }
}
