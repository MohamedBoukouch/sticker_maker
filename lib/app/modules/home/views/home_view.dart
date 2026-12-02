import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/widgets/app_bottom_navigation.dart';
import '../controllers/home_controller.dart';
import '../widgets/home_header.dart';
import '../widgets/category_tabs.dart';
import '../widgets/discovery_categories.dart';
import '../widgets/featured_banner.dart';
import '../widgets/sticker_section.dart';
import '../widgets/sticker_pack_card.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = width > 760 ? 700.0 : double.infinity;
    return Scaffold(
      bottomNavigationBar: const AppBottomNavigation(),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                const SliverToBoxAdapter(child: HomeHeader()),
                const SliverToBoxAdapter(child: CategoryTabs()),
                const SliverToBoxAdapter(child: DiscoveryCategories()),
                const SliverToBoxAdapter(child: FeaturedBanner()),
                SliverToBoxAdapter(
                  child: Obx(
                    () => Column(
                      children: controller.visibleSections
                          .map((section) => StickerSection(category: section))
                          .toList(),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Obx(
                    () => Column(
                      children: controller.visiblePacks
                          .map((pack) => StickerPackCard(pack: pack))
                          .toList(),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 18)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
