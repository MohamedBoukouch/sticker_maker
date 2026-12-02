import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import '../models/sticker_model.dart';


class StickerHistoryEntry {
  StickerHistoryEntry({required this.sticker, required this.action, required this.createdAt});
  final StickerModel sticker;
  final StickerHistoryAction action;
  final DateTime createdAt;
}
enum StickerHistoryAction { saved, downloaded, whatsapp, generated }
enum StickerHistoryFilter { all, saved, whatsapp, generated }


class StickerHistoryController extends GetxController {
  static const _native = MethodChannel('stickerly/native_actions');
  final entries = <StickerHistoryEntry>[].obs;
  final savedUrls = <String>{}.obs;
  final favorites = <StickerModel>[].obs;
  final selectedFilter = StickerHistoryFilter.all.obs;
  bool isSaved(StickerModel sticker) => savedUrls.contains(sticker.imageUrl);
  bool isFavorite(StickerModel sticker) => favorites.any((s) => s.imageUrl == sticker.imageUrl);

  List<StickerHistoryEntry> get filteredEntries => switch (selectedFilter.value) {
    StickerHistoryFilter.all => entries.toList(),
    StickerHistoryFilter.saved => entries.where((e) => e.action == StickerHistoryAction.saved).toList(),
    StickerHistoryFilter.whatsapp => entries.where((e) => e.action == StickerHistoryAction.whatsapp).toList(),
    StickerHistoryFilter.generated => entries.where((e) => e.action == StickerHistoryAction.generated).toList(),
  };
  void setFilter(StickerHistoryFilter filter) => selectedFilter.value = filter;

  @override
  void onInit() { super.onInit(); _load(); }

  Future<File> _storageFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/stickerly_history.json');
  }
  void toggleSave(StickerModel sticker) {
    if (isSaved(sticker)) {
      savedUrls.remove(sticker.imageUrl);
      entries.removeWhere((e) => e.sticker.imageUrl == sticker.imageUrl && e.action == StickerHistoryAction.saved);
    } else {
      savedUrls.add(sticker.imageUrl);
      _record(sticker, StickerHistoryAction.saved);
    }
    _persist();
  }
  bool addToFavorites(StickerModel sticker) {
    if (isFavorite(sticker)) return false;
    favorites.insert(0, sticker); savedUrls.add(sticker.imageUrl); _record(sticker, StickerHistoryAction.saved); _persist(); return true;
  }
  void removeFavorite(StickerModel sticker) { favorites.removeWhere((s) => s.imageUrl == sticker.imageUrl); savedUrls.remove(sticker.imageUrl); entries.removeWhere((e) => e.sticker.imageUrl == sticker.imageUrl && e.action == StickerHistoryAction.saved); _persist(); }
  void recordGenerated({required String label, required Uint8List previewBytes, String kind = 'image'}) {
    final sticker = StickerModel(imageUrl: 'local-generated-${DateTime.now().microsecondsSinceEpoch}', label: label, previewBytes: previewBytes);
    _record(sticker, StickerHistoryAction.generated); _persist();
  }
  void _record(StickerModel sticker, StickerHistoryAction action) {
    entries.removeWhere((e) => e.sticker.imageUrl == sticker.imageUrl && e.action == action);
    entries.insert(0, StickerHistoryEntry(sticker: sticker, action: action, createdAt: DateTime.now()));
  }
  Future<bool> download(StickerModel sticker) async {
    try {
      final result = await _native.invokeMethod<bool>('downloadSticker', {'url': sticker.imageUrl, 'label': sticker.label});
      if (result == true) { _record(sticker, StickerHistoryAction.downloaded); await _persist(); return true; }
      return false;
    } on MissingPluginException { return false; } on PlatformException { return false; }
  }
  Future<String> addToWhatsApp(StickerModel sticker) async {
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    try {
      final status = await _native.invokeMethod<String>('addStickerToWhatsApp', {'url': sticker.imageUrl, 'label': sticker.label});
      if (status == 'ok') { _record(sticker, StickerHistoryAction.whatsapp); await _persist(); }
      return status ?? 'error';
    } on MissingPluginException { return 'not_installed'; } on PlatformException { return 'error'; }
  }
  void removeEntry(StickerHistoryEntry entry) { entries.remove(entry); _persist(); }
  String actionLabel(StickerHistoryAction action) => switch (action) { StickerHistoryAction.saved => 'Saved', StickerHistoryAction.downloaded => 'Downloaded', StickerHistoryAction.whatsapp => 'Added to WhatsApp', StickerHistoryAction.generated => 'Generated' };
  IconData actionIcon(StickerHistoryAction action) => switch (action) { StickerHistoryAction.saved => Icons.bookmark_rounded, StickerHistoryAction.downloaded => Icons.download_done_rounded, StickerHistoryAction.whatsapp => Icons.chat_rounded, StickerHistoryAction.generated => Icons.auto_awesome_rounded };
  Future<void> clearHistory() async { entries.clear(); savedUrls.clear(); favorites.clear(); await _persist(); }
  Map<String, dynamic> _entryToJson(StickerHistoryEntry e) => {
    'url': e.sticker.imageUrl, 'label': e.sticker.label, 'color': e.sticker.color,
    'preview': e.sticker.previewBytes == null ? null : base64Encode(e.sticker.previewBytes!),
    'action': e.action.name, 'date': e.createdAt.toIso8601String(),
  };
  Future<void> _persist() async { try { final file = await _storageFile(); await file.writeAsString(jsonEncode({'entries': entries.map(_entryToJson).toList(), 'saved': savedUrls.toList()})); } catch (_) {} }
  Future<void> _load() async {
    try {
      final file = await _storageFile(); if (!await file.exists()) return;
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      savedUrls.addAll((json['saved'] as List? ?? []).cast<String>());
      for (final raw in (json['entries'] as List? ?? [])) {
        final m = Map<String, dynamic>.from(raw as Map);
        final action = StickerHistoryAction.values.firstWhere((a) => a.name == m['action'], orElse: () => StickerHistoryAction.saved);
        final preview = m['preview'] == null ? null : Uint8List.fromList(base64Decode(m['preview'] as String));
        entries.add(StickerHistoryEntry(sticker: StickerModel(imageUrl: m['url'] as String? ?? '', label: m['label'] as String? ?? 'Sticker', color: m['color'] as int? ?? 0xFFF2F1F7, previewBytes: preview), action: action, createdAt: DateTime.tryParse(m['date'] as String? ?? '') ?? DateTime.now()));
      }
      favorites.assignAll(entries.where((e) => e.action == StickerHistoryAction.saved).map((e) => e.sticker));
    } catch (_) {}
  }
}
