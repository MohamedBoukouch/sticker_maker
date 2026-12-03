import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ffmpeg_kit_flutter/ffmpeg_kit.dart';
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
      final result = await _native.invokeMethod<bool>('downloadSticker', {'url': sticker.originalUrl ?? sticker.imageUrl, 'label': sticker.label});
      if (result == true) { _record(sticker, StickerHistoryAction.downloaded); await _persist(); return true; }
      return false;
    } on MissingPluginException { return false; } on PlatformException { return false; }
  }
  Future<String> addToWhatsApp(StickerModel sticker) async {
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    final url = sticker.whatsappUrl ?? sticker.imageUrl;

    // GIPHY stickers are animated. Re-encode them to a genuine 512x512
    // animated WebP so they stay animated inside WhatsApp (never a static
    // frame), then add them to the animated "TaStickers Animated" pack.
    if (sticker.giphyId != null) {
      try {
        final bytes = await _encodeAnimatedFromUrl(url);
        if (bytes == null) return 'error:encode';
        final status = await _native.invokeMethod<String>(
              'addAnimatedStickerBytesToWhatsApp',
              {'bytes': bytes, 'label': sticker.label},
            ) ??
            'error';
        if (status == 'ok') {
          _record(sticker, StickerHistoryAction.whatsapp);
          await _persist();
        }
        return status;
      } on MissingPluginException {
        return 'not_installed';
      } on PlatformException {
        return 'error';
      }
    }

    // Non-GIPHY (local/static) stickers: let native convert to a static sticker.
    try {
      final status = await _native.invokeMethod<String>('addStickerToWhatsApp', {'url': url, 'label': sticker.label});
      if (status == 'ok') { _record(sticker, StickerHistoryAction.whatsapp); await _persist(); }
      return status ?? 'error';
    } on MissingPluginException { return 'not_installed'; } on PlatformException { return 'error'; }
  }

  /// Downloads [url] and encodes it to a 512x512 animated WebP (<500KB).
  Future<Uint8List?> _encodeAnimatedFromUrl(String url) async {
    if (url.isEmpty) return null;
    File? src;
    File? out;
    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      final bytes = await consolidateHttpClientResponseBytes(response);
      client.close();
      if (bytes.isEmpty) return null;

      final dir = await getTemporaryDirectory();
      src = File('${dir.path}/wa_src_${DateTime.now().millisecondsSinceEpoch}');
      await src.writeAsBytes(bytes);
      out = File('${dir.path}/wa_out_${DateTime.now().millisecondsSinceEpoch}.webp');

      Future<bool> run(int quality, int seconds) async {
        final args = <String>[
          '-y', '-threads', '1', '-i', src!.path,
          '-t', '$seconds',
          '-vf',
          'fps=15,scale=512:512:force_original_aspect_ratio=decrease,'
              'pad=512:512:(ow-iw)/2:(oh-ih)/2:color=black',
          '-c:v', 'libwebp',
          '-q:v', '$quality',
          '-loop', '0',
          '-an',
          out!.path,
        ];
        final session = await FFmpegKit.executeWithArguments(args);
        final rc = await session.getReturnCode();
        return rc != null && rc.isValueSuccess();
      }

      if (!await run(55, 8)) return null;
      var result = await out!.readAsBytes();
      if (result.length > 500 * 1024) {
        if (!await run(35, 6)) return null;
        result = await out!.readAsBytes();
      }
      if (result.length > 500 * 1024) return null;
      return result;
    } catch (_) {
      return null;
    } finally {
      if (src != null && await src.exists()) { try { await src.delete(); } catch (_) {} }
      if (out != null && await out.exists()) { try { await out.delete(); } catch (_) {} }
    }
  }
  void removeEntry(StickerHistoryEntry entry) { entries.remove(entry); _persist(); }
  String actionLabel(StickerHistoryAction action) => switch (action) { StickerHistoryAction.saved => 'Saved', StickerHistoryAction.downloaded => 'Downloaded', StickerHistoryAction.whatsapp => 'Added to WhatsApp', StickerHistoryAction.generated => 'Generated' };
  IconData actionIcon(StickerHistoryAction action) => switch (action) { StickerHistoryAction.saved => Icons.bookmark_rounded, StickerHistoryAction.downloaded => Icons.download_done_rounded, StickerHistoryAction.whatsapp => Icons.chat_rounded, StickerHistoryAction.generated => Icons.auto_awesome_rounded };
  Future<void> clearHistory() async { entries.clear(); savedUrls.clear(); favorites.clear(); await _persist(); }
  Map<String, dynamic> _entryToJson(StickerHistoryEntry e) => {
    'url': e.sticker.imageUrl, 'label': e.sticker.label, 'color': e.sticker.color,
    'preview': e.sticker.previewBytes == null ? null : base64Encode(e.sticker.previewBytes!),
    'giphyId': e.sticker.giphyId, 'originalUrl': e.sticker.originalUrl, 'whatsappUrl': e.sticker.whatsappUrl,
    'username': e.sticker.username, 'width': e.sticker.width, 'height': e.sticker.height,
    'duration': e.sticker.duration, 'rating': e.sticker.rating, 'formats': e.sticker.formats,
    'analyticsOnLoad': e.sticker.analyticsOnLoad, 'analyticsOnClick': e.sticker.analyticsOnClick, 'analyticsOnSend': e.sticker.analyticsOnSend,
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
        entries.add(StickerHistoryEntry(sticker: StickerModel(
          imageUrl: m['url'] as String? ?? '',
          label: m['label'] as String? ?? 'Sticker',
          color: m['color'] as int? ?? 0xFFF2F1F7,
          previewBytes: preview,
          giphyId: m['giphyId'] as String?,
          originalUrl: m['originalUrl'] as String?,
          whatsappUrl: m['whatsappUrl'] as String?,
          username: m['username'] as String?,
          width: m['width'] as int?,
          height: m['height'] as int?,
          duration: (m['duration'] as num?)?.toDouble(),
          rating: m['rating'] as String?,
          formats: (m['formats'] as List? ?? const []).whereType<String>().toList(),
          analyticsOnLoad: m['analyticsOnLoad'] as String?,
          analyticsOnClick: m['analyticsOnClick'] as String?,
          analyticsOnSend: m['analyticsOnSend'] as String?,
        ), action: action, createdAt: DateTime.tryParse(m['date'] as String? ?? '') ?? DateTime.now()));
      }
      favorites.assignAll(entries.where((e) => e.action == StickerHistoryAction.saved).map((e) => e.sticker));
    } catch (_) {}
  }
}
