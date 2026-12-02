import 'package:flutter/material.dart';
import '../models/sticker_model.dart';
import 'sticker_tile.dart';
import '../../../core/theme/app_theme.dart';

class StickerPackCard extends StatelessWidget {
  const StickerPackCard({super.key, required this.pack});
  final StickerPackModel pack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    pack.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0EFF5),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        pack.plus ? Icons.workspace_premium : Icons.add_circle,
                        color: pack.plus ? AppTheme.purple : Colors.green,
                        size: 17,
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'Add',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${pack.creator} • ${pack.downloads}',
                    style: const TextStyle(
                        color: Color(0xFF898894), fontSize: 12),
                  ),
                ),
                Text(
                  pack.age,
                  style: const TextStyle(
                      color: Color(0xFF898894), fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: pack.stickers.take(10).length,
                itemBuilder: (context, index) =>
                    StickerTile(sticker: pack.stickers[index], size: 88),
                separatorBuilder: (_, __) => const SizedBox(width: 8),
              ),
            ),
          ],
        ),
      );
}