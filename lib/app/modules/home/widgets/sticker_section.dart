import 'package:flutter/material.dart';
import '../models/sticker_model.dart';
import 'sticker_tile.dart';
import '../../../core/theme/app_theme.dart';

class StickerSection extends StatelessWidget {
  const StickerSection({super.key, required this.category});
  final StickerCategoryModel category;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Text(
                  category.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
                const Spacer(),
                const Text(
                  'See all',
                  style: TextStyle(
                    color: AppTheme.purple,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(Icons.chevron_right_rounded,
                    color: AppTheme.purple, size: 18),
              ],
            ),
          ),
          SizedBox(
            height: 100,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: category.stickers.take(10).length,
              itemBuilder: (context, index) =>
                  StickerTile(sticker: category.stickers[index], size: 88),
              separatorBuilder: (_, __) => const SizedBox(width: 10),
            ),
          ),
        ],
      );
}