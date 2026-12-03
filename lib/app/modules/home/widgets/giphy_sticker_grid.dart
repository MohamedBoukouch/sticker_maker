import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/giphy_sticker_controller.dart';
import 'sticker_tile.dart';

class GiphyStickerGrid extends StatelessWidget {
  const GiphyStickerGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<GiphyStickerController>();
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 700 ? 4 : 3;
    return Obx(() {
      if (controller.isLoading.value && controller.stickers.isEmpty) {
        return const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator(color: AppTheme.purple)));
      }
      if (controller.errorMessage.value.isNotEmpty && controller.stickers.isEmpty) {
        return Padding(padding: const EdgeInsets.fromLTRB(24, 38, 24, 50), child: Column(children: [
          const Icon(Icons.sticky_note_2_outlined, size: 42, color: Color(0xFFAAA6B8)),
          const SizedBox(height: 12), Text(controller.errorMessage.value, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.ink, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14), OutlinedButton.icon(onPressed: controller.refresh, icon: const Icon(Icons.refresh), label: const Text('Try again')),
        ]));
      }
      if (controller.stickers.isEmpty) {
        return const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('No stickers found. Try another category or keyword.')));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 15, 16, 12), child: Row(children: [
          const Expanded(child: Text('Discover stickers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.ink))),
          Text('${controller.totalCount.value} results', style: const TextStyle(fontSize: 11, color: Color(0xFF8D8A9A))),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: controller.stickers.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1),
          itemBuilder: (context, index) => StickerTile(sticker: controller.stickers[index].toSticker(), size: (width - 32 - (columns - 1) * 10) / columns),
        )),
        if (controller.isLoadingMore.value)
          const Padding(padding: EdgeInsets.all(18), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.purple)))),
        if (controller.hasMore.value && !controller.isLoadingMore.value)
          Padding(padding: const EdgeInsets.all(14), child: Center(child: TextButton(onPressed: controller.loadMore, child: const Text('Load more stickers')))),
        const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 18), child: Center(child: Text('Powered by GIPHY', style: TextStyle(fontSize: 11, color: Color(0xFF888594), fontWeight: FontWeight.w700)))),
      ]);
    });
  }
}
