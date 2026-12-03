import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bottom_navigation.dart';
import '../controllers/create_controller.dart';
import 'sticker_editor_view.dart';
import '../../home/controllers/sticker_history_controller.dart';
import '../../home/models/sticker_model.dart';

class CreateView extends GetView<CreateController> {
  const CreateView({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: AppTheme.background,
      bottomNavigationBar: const AppBottomNavigation(),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width > 760 ? 700 : double.infinity),
            child: Obx(() => IndexedStack(
              index: controller.activeTab.value,
              children: [
                _createLanding(),
                _collectionPage('Drafts', controller.drafts, isDraft: true),
                _collectionPage('My stickers', controller.created, isDraft: false),
              ],
            )),
          ),
        ),
      ),
    );
  }


  Widget _createLanding() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
    children: [
      Row(children: [
        const Expanded(child: Text('Create sticker', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: AppTheme.ink))),
      ]),
      const SizedBox(height: 12),
      _modeSelector(),
      const SizedBox(height: 16),
      _featureCard(
        icon: Icons.image_outlined,
        title: 'Create from media',
        subtitle: 'Choose a photo, GIF or video and edit it',
        onTap: () => Get.to(() => StickerEditorView(initialMode: controller.selectedMode.value)),
      ),
      const SizedBox(height: 12),
      _aiCard(),
      const SizedBox(height: 24),
      const Text('My stickers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.ink)),
      const SizedBox(height: 12),
      _createdGrid(),
      const SizedBox(height: 26),
      _tipsCard(),
    ],
  );


  Widget _modeSelector() => Obx(() => Row(children: ['Regular', 'Animated'].map((mode) {
    final active = controller.selectedMode.value == mode;
    return Expanded(child: Padding(
      padding: EdgeInsets.only(right: mode == 'Regular' ? 8 : 0),
      child: InkWell(
        onTap: () => controller.selectMode(mode),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 86,
          decoration: BoxDecoration(color: active ? const Color(0xFFEDE9FF) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: active ? AppTheme.purple : const Color(0xFFE6E4EC))),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(mode == 'Regular' ? Icons.image_rounded : Icons.movie_creation_outlined, color: AppTheme.purple, size: 25),
            const SizedBox(height: 6),
            Text(mode, style: const TextStyle(color: AppTheme.ink, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    ));
  }).toList()));

  Widget _featureCard({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) => _card(
    InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(children: [
        Container(width: 54, height: 54, decoration: BoxDecoration(color: const Color(0xFFEDE9FF), borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: AppTheme.purple, size: 28)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppTheme.ink)), const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: Color(0xFF777586), fontSize: 12))])),
        const Icon(Icons.chevron_right_rounded, color: AppTheme.purple),
      ]),
    )),
  );


  Widget _aiCard() => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF7357F5), Color(0xFF9878FF)]), borderRadius: BorderRadius.circular(20)),
    child: Row(children: [
      const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 30),
      const SizedBox(width: 12),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Create with AI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)), SizedBox(height: 4), Text('Turn an idea into a sticker concept', style: TextStyle(color: Colors.white70, fontSize: 12))])),
      TextButton(onPressed: () => Get.snackbar('Create with AI', 'This is a premium feature service and is coming soon.', snackPosition: SnackPosition.BOTTOM), style: TextButton.styleFrom(backgroundColor: Colors.white), child: const Text('Try', style: TextStyle(color: AppTheme.purple, fontWeight: FontWeight.bold))),
    ]),
  );

  Widget _createdGrid() {
    final history = Get.find<StickerHistoryController>();
    return Obx(() {
      final fetched = history.entries
          .where((entry) => entry.action == StickerHistoryAction.saved && entry.sticker.giphyId != null)
          .map((entry) => entry.sticker)
          .toList();
      if (controller.created.isEmpty && fetched.isEmpty) {
        return _card(const Padding(
          padding: EdgeInsets.all(16),
          child: Text('No stickers yet. Create or save a sticker and it will appear here.',
              style: TextStyle(color: Color(0xFF858392), fontSize: 13)),
        ));
      }
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          ...controller.created.map(_createdTile),
          ...fetched.map(_fetchedTile),
        ],
      );
    });
  }

  Widget _fetchedTile(StickerModel sticker) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: () async {
      final source = sticker.originalUrl;
      if (source == null || source.isEmpty) {
        Get.snackbar('Cannot edit sticker', 'The original media source is unavailable.');
        return;
      }
      final lower = source.toLowerCase().split('?').first;
      final draft = await controller.importFetchedSticker(
        sourceUrl: source,
        title: sticker.label,
        kind: lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg') ? 'image' : 'gif',
        previewBytes: sticker.previewBytes,
      );
      if (draft == null) {
        Get.snackbar('Could not open sticker', 'The original media could not be downloaded. Check your connection and try again.');
        return;
      }
      Get.to(() => StickerEditorView(draft: draft));
    },
    child: Container(
      width: 92,
      height: 92,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEAE8F1))),
      child: Image.network(sticker.imageUrl, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.sticky_note_2_outlined, color: AppTheme.purple)),
    ),
  );

  Widget _createdTile(CreationItem e) => Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEAE8F1)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            InkWell(
              onTap: () => Get.to(() => StickerEditorView(draft: e, isCreated: true)),
              child: e.previewBytes != null && e.previewBytes!.isNotEmpty
                  ? Image.memory(Uint8List.fromList(e.previewBytes!), fit: BoxFit.cover)
                  : const Icon(Icons.sticky_note_2_outlined, color: AppTheme.purple),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: Material(
                color: Colors.black.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Delete sticker',
                  iconSize: 16,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                  onPressed: () => _confirmDeleteCreated(e),
                ),
              ),
            ),
          ],
        ),
      );

  Future<void> _confirmDeleteCreated(CreationItem item) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete sticker?'),
        content: Text('“${item.title}” will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Get.back(result: true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE23C3C)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) controller.deleteCreated(item);
  }

  Widget _workspaceTile(String label, IconData icon, int count, VoidCallback tap) => _card(InkWell(
    onTap: tap, borderRadius: BorderRadius.circular(16),
    child: Padding(padding: const EdgeInsets.all(15), child: Row(children: [Icon(icon, color: AppTheme.purple), const SizedBox(width: 8), Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.ink))), Text('$count', style: const TextStyle(color: AppTheme.purple, fontWeight: FontWeight.w800))])),
  ));

  Widget _tipsCard() => _card(const Padding(padding: EdgeInsets.all(16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.tips_and_updates_outlined, color: AppTheme.purple), SizedBox(width: 10), Expanded(child: Text('Tip: add a photo, place text anywhere on your canvas, and layer images to build your sticker.', style: TextStyle(color: Color(0xFF6E6C7D), fontSize: 13, height: 1.45)))])));

  Widget _collectionPage(String title, RxList<CreationItem> items, {required bool isDraft}) => Obx(() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
    children: [
      Row(children: [IconButton(onPressed: () => controller.activeTab.value = 0, icon: const Icon(Icons.arrow_back_rounded)), Expanded(child: Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppTheme.ink))), if (items.isNotEmpty) Text('${items.length}', style: const TextStyle(color: AppTheme.purple, fontWeight: FontWeight.bold))]),
      const SizedBox(height: 16),
      if (items.isEmpty) _empty(title) else ...items.map((item) => _creationTile(item, isDraft)),
    ],
  ));


  Widget _creationTile(CreationItem item, bool isDraft) => _card(ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    leading: _preview(item.previewBytes),
    title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.ink)),
    subtitle: Text('${item.kind} • ${item.createdAt.substring(0, 10)}', style: const TextStyle(fontSize: 12)),
    trailing: isDraft ? const Icon(Icons.edit_outlined, color: AppTheme.purple) : const Icon(Icons.sticky_note_2_outlined, color: AppTheme.purple),
    onTap: () => Get.to(() => StickerEditorView(draft: item, isCreated: !isDraft)),
  ));

  Widget _preview(List<int>? bytes) {
    if (bytes != null && bytes.isNotEmpty) return ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(Uint8List.fromList(bytes), width: 56, height: 56, fit: BoxFit.cover));
    return Container(width: 56, height: 56, decoration: BoxDecoration(color: const Color(0xFFEDE9FF), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.sticky_note_2_outlined, color: AppTheme.purple));
  }

  Widget _empty(String title) => Center(child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 80),
    child: Column(children: [
      Container(width: 82, height: 82, decoration: const BoxDecoration(color: Color(0xFFEDE9FF), shape: BoxShape.circle), child: const Icon(Icons.sticky_note_2_outlined, color: AppTheme.purple, size: 36)),
      const SizedBox(height: 14), Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.ink, fontSize: 17)),
      const SizedBox(height: 6), const Text('Nothing here yet', style: TextStyle(color: Color(0xFF858392))), const SizedBox(height: 14),
      FilledButton(onPressed: () => controller.activeTab.value = 0, child: const Text('Create a sticker')),
    ]),
  ));

  Widget _card(Widget child) => Container(margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFEAE8F1)), boxShadow: const [BoxShadow(color: Color(0x05000000), blurRadius: 10, offset: Offset(0, 3))]), child: child);
}
