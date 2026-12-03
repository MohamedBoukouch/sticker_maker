import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../controllers/giphy_sticker_controller.dart';
import '../../../core/theme/app_theme.dart';

class DiscoveryCategories extends StatefulWidget {
  const DiscoveryCategories({super.key});

  @override
  State<DiscoveryCategories> createState() => _DiscoveryCategoriesState();
}

class _DiscoveryCategoriesState extends State<DiscoveryCategories> {
  late final HomeController home;
  late final GiphyStickerController giphy;

  @override
  void initState() {
    super.initState();
    home = Get.find<HomeController>();
    giphy = Get.find<GiphyStickerController>();
  }

  @override
  Widget build(BuildContext context) {
    final items = home.categoryDiscoveries;
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return SizedBox(
            width: 84,
            child: InkWell(
              borderRadius: BorderRadius.circular(44),
              onTap: () => home.selectDiscovery(item.$1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipOval(
                    child: FutureBuilder<String?>(
                      future: giphy.discoveryPreview(item.$2),
                      builder: (context, snapshot) {
                        final url = snapshot.data;
                        if (url == null || url.isEmpty) {
                          return Container(
                            width: 72,
                            height: 72,
                            color: const Color(0xFFECE9FF),
                            alignment: Alignment.center,
                            child: snapshot.connectionState == ConnectionState.waiting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.purple,
                                    ),
                                  )
                                : const Icon(
                                    Icons.auto_awesome_rounded,
                                    color: AppTheme.purple,
                                  ),
                          );
                        }
                        return Image.network(
                          url,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 72,
                            height: 72,
                            color: const Color(0xFFECE9FF),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.sticky_note_2_outlined,
                              color: AppTheme.purple,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.$1,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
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
