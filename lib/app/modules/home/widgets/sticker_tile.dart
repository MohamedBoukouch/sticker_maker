import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/sticker_history_controller.dart';
import '../controllers/giphy_sticker_controller.dart';
import '../models/sticker_model.dart';
import '../../../services/whatsapp_export_service.dart';

class StickerTile extends StatefulWidget {
  const StickerTile({super.key, required this.sticker, this.size = 88});
  final StickerModel sticker;
  final double size;

  @override
  State<StickerTile> createState() => _StickerTileState();
}

class _StickerTileState extends State<StickerTile> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _trackView();
  }

  @override
  void didUpdateWidget(covariant StickerTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sticker.giphyId != widget.sticker.giphyId) _trackView();
  }

  void _trackView() {
    final id = widget.sticker.giphyId;
    if (id == null || !Get.isRegistered<GiphyStickerController>()) return;
    final controller = Get.find<GiphyStickerController>();
    final match = controller.findById(id);
    if (match != null) controller.trackVisible(match);
  }

  @override
  Widget build(BuildContext context) {
    final history = Get.find<StickerHistoryController>();
    final sticker = widget.sticker;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(children: [
        Positioned.fill(
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: () {
              if (sticker.giphyId != null && Get.isRegistered<GiphyStickerController>()) {
                final c = Get.find<GiphyStickerController>();
                final match = c.findById(sticker.giphyId);
                if (match != null) c.trackTap(match);
              }
              showStickerActions(context, sticker);
            },
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: Color(sticker.color), borderRadius: BorderRadius.circular(15)),
              child: Image.network(
                sticker.imageUrl,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                loadingBuilder: (_, child, progress) => progress == null ? child : const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.black26),
              ),
            ),
          ),
        ),
        Positioned(right: 3, top: 3, child: Obx(() => Material(
          color: Colors.white.withOpacity(.92),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => history.toggleSave(sticker),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Icon(history.isSaved(sticker) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 16, color: history.isSaved(sticker) ? const Color(0xFF7357F5) : Colors.black54),
            ),
          ),
        ))),
      ]),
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
                    final status = await WhatsAppExportService.export(
                      registerSticker: () => history.addToWhatsApp(sticker),
                    );
                    if (status == 'ok' && sticker.giphyId != null && Get.isRegistered<GiphyStickerController>()) {
                      final c = Get.find<GiphyStickerController>();
                      final match = c.findById(sticker.giphyId);
                      if (match != null) c.trackSend(match);
                    }
                    if (!context.mounted) return;
                    WhatsAppExportService.showResultMessage(status);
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