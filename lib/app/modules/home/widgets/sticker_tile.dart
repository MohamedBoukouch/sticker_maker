import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/sticker_history_controller.dart';
import '../models/sticker_model.dart';

class StickerTile extends StatelessWidget {
  const StickerTile({super.key, required this.sticker, this.size = 88});
  final StickerModel sticker;
  final double size;

  @override
  Widget build(BuildContext context) {
    final history = Get.find<StickerHistoryController>();
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => showStickerActions(context, sticker),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Color(sticker.color),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Image.network(
                  sticker.imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.broken_image_outlined,
                          color: Colors.black26),
                ),
              ),
            ),
          ),
          Positioned(
            right: 3,
            top: 3,
            child: Obx(
              () => Material(
                color: Colors.white.withOpacity(.92),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => history.toggleSave(sticker),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Icon(
                      history.isSaved(sticker)
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 16,
                      color: history.isSaved(sticker)
                          ? const Color(0xFF7357F5)
                          : Colors.black54,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void showStickerActions(BuildContext context, StickerModel sticker) {
  final history = Get.find<StickerHistoryController>();
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    isScrollControlled: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 154,
            width: 180,
            decoration: BoxDecoration(
              color: const Color(0xFFF6F5FA),
              borderRadius: BorderRadius.circular(18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.network(
                sticker.imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            sticker.label,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    final ok = await history.download(sticker);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Saved to your Downloads/Stickerly folder.'
                                : 'Could not download the sticker. Check your connection and try again.',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Download'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    final status = await history.addToWhatsApp(sticker);
                    if (!context.mounted) return;
                    final message = switch (status) {
                      'ok' =>
                        'Opening WhatsApp — add the pack to your stickers.',
                      'no_whatsapp' =>
                        'WhatsApp is not installed on this device.',
                      'ios' =>
                        'WhatsApp sticker packs are Android only.',
                      'not_installed' =>
                        'Native sticker support is missing — fully rebuild the app (not hot reload).',
                      'cancelled' => 'Add sticker pack cancelled.',
                      'busy' => 'Please wait for the current request.',
                      'error:download' =>
                        'Could not download the sticker. Check your connection and try again.',
                      _ => 'Could not open WhatsApp. Please try again.',
                    };
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(message)));
                  },
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('WhatsApp', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25A45A), foregroundColor: Colors.white, minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                history.toggleSave(sticker);
                Navigator.pop(sheetContext);
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save to my History'),
            ),
          ),
        ],
      ),
    ),
  );
}