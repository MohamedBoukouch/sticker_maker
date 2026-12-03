import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/widgets/app_bottom_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/controllers/sticker_history_controller.dart';
import '../../create/controllers/create_controller.dart';
import '../../create/views/sticker_editor_view.dart';

class HistoryView extends StatelessWidget {
  const HistoryView({super.key});
  @override
  Widget build(BuildContext context) {
    final history = Get.find<StickerHistoryController>();
    return Scaffold(
      backgroundColor: AppTheme.background,
      bottomNavigationBar: const AppBottomNavigation(),
      appBar: AppBar(backgroundColor: AppTheme.background, title: const Text('Sticker History', style: TextStyle(fontWeight: FontWeight.w800)), actions: [IconButton(onPressed: history.clearHistory, tooltip: 'Clear history', icon: const Icon(Icons.delete_sweep_outlined))]),
      body: Column(children: [
        SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          _filter(history, StickerHistoryFilter.all, 'All'),
          _filter(history, StickerHistoryFilter.saved, 'Saved'),
          _filter(history, StickerHistoryFilter.whatsapp, 'WhatsApp'),
          _filter(history, StickerHistoryFilter.generated, 'Generated'),
        ])),
        Expanded(child: Obx(() {
          final items = history.filteredEntries;
          if (items.isEmpty) return _empty(history.selectedFilter.value);
          return ListView.separated(padding: const EdgeInsets.fromLTRB(16, 12, 16, 22), itemCount: items.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (context, index) {
            final entry = items[index];
            final editableFetched = entry.sticker.giphyId != null && entry.sticker.originalUrl != null;
            return InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap: editableFetched ? () async {
                final create = Get.isRegistered<CreateController>() ? Get.find<CreateController>() : Get.put(CreateController(), permanent: true);
                final source = entry.sticker.originalUrl!;
                const kind = 'gif'; // GIPHY source is retained as animated media for FFmpeg export.
                final draft = await create.importFetchedSticker(sourceUrl: source, title: entry.sticker.label, kind: kind, previewBytes: entry.sticker.previewBytes);
                if (draft == null) {
                  Get.snackbar('Could not open sticker', 'The original animated media could not be downloaded. Check your connection and try again.');
                  return;
                }
                Get.to(() => StickerEditorView(draft: draft));
              } : null,
              child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFEAE8F1))), child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(width: 72, height: 72, color: Color(entry.sticker.color), child: _preview(entry.sticker.previewBytes, entry.sticker.imageUrl))),
                const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(entry.sticker.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.ink)), const SizedBox(height: 6), Row(children: [Icon(history.actionIcon(entry.action), size: 15, color: entry.action == StickerHistoryAction.whatsapp ? const Color(0xFF25A45A) : AppTheme.purple), const SizedBox(width: 5), Expanded(child: Text(history.actionLabel(entry.action), style: const TextStyle(fontSize: 12, color: Color(0xFF777684))))]), const SizedBox(height: 4), Text(_date(entry.createdAt), style: const TextStyle(fontSize: 11, color: Color(0xFF9997A5))), if (editableFetched) const Text('Tap to edit', style: TextStyle(fontSize: 11, color: AppTheme.purple, fontWeight: FontWeight.w700))])), if (editableFetched) const Icon(Icons.edit_outlined, color: AppTheme.purple, size: 20), IconButton(onPressed: () => history.removeEntry(entry), icon: const Icon(Icons.close_rounded, color: Color(0xFF92909D), size: 20))
              ])),
            );
          });
        }))
      ]),
    );
  }
  Widget _filter(StickerHistoryController c, StickerHistoryFilter filter, String label) => Obx(() { final active = c.selectedFilter.value == filter; return Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(label), selected: active, onSelected: (_) => c.setFilter(filter), selectedColor: const Color(0xFFEDE9FF), backgroundColor: Colors.white, labelStyle: TextStyle(color: active ? AppTheme.purple : AppTheme.ink, fontWeight: active ? FontWeight.w700 : FontWeight.w500), side: BorderSide(color: active ? AppTheme.purple.withOpacity(.35) : const Color(0xFFE7E5ED)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)))); });
  Widget _preview(Uint8List? bytes, String path) { if (bytes != null && bytes.isNotEmpty) return Image.memory(bytes, fit: BoxFit.contain); if (path.startsWith('/') && File(path).existsSync()) return Image.file(File(path), fit: BoxFit.contain); if (path.startsWith('http')) return Image.network(path, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.sticky_note_2_outlined, color: AppTheme.purple)); return const Icon(Icons.sticky_note_2_outlined, color: AppTheme.purple); }
  Widget _empty(StickerHistoryFilter filter) { final label = switch (filter) { StickerHistoryFilter.saved => 'No saved stickers yet', StickerHistoryFilter.whatsapp => 'No WhatsApp stickers yet', StickerHistoryFilter.generated => 'No stickers generated yet', StickerHistoryFilter.all => 'Your sticker activity will appear here' }; return Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.history_rounded, size: 58, color: Color(0xFFB8B4CC)), const SizedBox(height: 14), Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF393747))), const SizedBox(height: 6), const Text('Save, download, create or add stickers to WhatsApp to see them here.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF888695))) ]))); }
  String _date(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
