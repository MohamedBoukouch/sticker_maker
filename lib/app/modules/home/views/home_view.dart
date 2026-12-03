import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/widgets/app_bottom_navigation.dart';
import '../controllers/home_controller.dart';
import '../controllers/giphy_sticker_controller.dart';
import '../widgets/home_header.dart';
import '../widgets/category_tabs.dart';
import '../widgets/discovery_categories.dart';
import '../widgets/featured_banner.dart';
import '../widgets/giphy_sticker_grid.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = width > 760 ? 700.0 : double.infinity;
    final giphy = Get.find<GiphyStickerController>();
    return Scaffold(
      bottomNavigationBar: const AppBottomNavigation(),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: RefreshIndicator(
              color: const Color(0xFF7357F5),
              onRefresh: giphy.refresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.metrics.extentAfter < 500) giphy.loadMore();
                  return false;
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  slivers: const [
                    SliverToBoxAdapter(child: HomeHeader()),
                    SliverToBoxAdapter(child: CategoryTabs()),
                    SliverToBoxAdapter(child: DiscoveryCategories()),
                    SliverToBoxAdapter(child: FeaturedBanner()),
                    SliverToBoxAdapter(child: GiphyStickerGrid()),
                    SliverToBoxAdapter(child: SizedBox(height: 18)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
