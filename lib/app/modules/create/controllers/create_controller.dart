import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class CreationItem {
  CreationItem({String? id, required this.title, required this.path, required this.kind, required this.createdAt, this.previewBytes, this.payload = const {}}) : id = id ?? 'sticker_${DateTime.now().microsecondsSinceEpoch}';
  final String id;
  final String title;
  final String path;
  final String kind;
  final String createdAt;
  final List<int>? previewBytes;
  final Map<String, dynamic> payload;
}


class CreateController extends GetxController {
  final promptController = TextEditingController();
  final prompt = ''.obs;
  final selectedMode = 'Regular'.obs;
  final selectedMediaType = 'image'.obs;
  final selectedMediaPath = ''.obs;
  final drafts = <CreationItem>[].obs;
  final created = <CreationItem>[].obs;
  final activeTab = 0.obs;
  final picker = ImagePicker();

  void setPrompt(String value) => prompt.value = value;
  void selectMode(String value) => selectedMode.value = value;
  void useTemplate(String text) { promptController.text = text; prompt.value = text; promptController.selection = TextSelection.collapsed(offset: text.length); }

  Future<void> pickMedia(String type) async {
    selectedMediaType.value = type;
    try {
      XFile? picked;
      if (type == 'image') picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
      if (type == 'gif') picked = await picker.pickMedia();
      if (type == 'video') picked = await picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 10));
      if (picked != null) selectedMediaPath.value = picked.path;
    } catch (_) { _toast('Could not open media picker.'); }
  }

  void createSticker() {
    if (prompt.value.trim().isEmpty && selectedMediaPath.value.isEmpty) {
      _toast('Add a prompt or choose a photo, GIF, or video to continue.');
      return;
    }
    _toast('Sticker created successfully.');
  }

  void addDraft({String? id, required String path, required String kind, String title = 'Untitled sticker', List<int>? previewBytes, Map<String, dynamic> payload = const {}}) {
    final item = CreationItem(id: id, title: title, path: path, kind: kind, createdAt: DateTime.now().toIso8601String(), previewBytes: previewBytes, payload: payload);
    drafts.removeWhere((e) => e.id == item.id);
    drafts.insert(0, item);
    _toast('Draft saved.');
    _persist();
  }

  void updateDraft({required CreationItem original, required String path, required String kind, List<int>? previewBytes, required Map<String, dynamic> payload}) {
    final index = drafts.indexWhere((e) => e.id == original.id);
    final updated = CreationItem(id: original.id, title: original.title, path: path, kind: kind, createdAt: DateTime.now().toIso8601String(), previewBytes: previewBytes, payload: payload);
    if (index >= 0) drafts[index] = updated; else drafts.insert(0, updated);
    drafts.refresh();
    _persist();
  }

  void deleteCreated(CreationItem item) {
    created.removeWhere((e) => e.id == item.id);
    _persist();
    _toast('Sticker deleted.');
  }

  void addCreated({String? id, required String path, required String kind, String title = 'Sticker', List<int>? previewBytes, Map<String, dynamic> payload = const {}}) {
    final item = CreationItem(id: id, title: title, path: path, kind: kind, createdAt: DateTime.now().toIso8601String(), previewBytes: previewBytes, payload: payload);
    created.removeWhere((e) => e.id == item.id);
    created.insert(0, item);
    _persist();
  }

  void updateCreated({required CreationItem original, required String path, required String kind, List<int>? previewBytes, required Map<String, dynamic> payload}) {
    final index = created.indexWhere((e) => e.id == original.id);
    final updated = CreationItem(id: original.id, title: original.title, path: path, kind: kind, createdAt: DateTime.now().toIso8601String(), previewBytes: previewBytes, payload: payload);
    if (index >= 0) created[index] = updated; else created.insert(0, updated);
    created.refresh();
    _persist();
  }

  Future<CreationItem?> importFetchedSticker({required String sourceUrl, required String title, required String kind, List<int>? previewBytes}) async {
    final existing = drafts.where((item) => item.payload['sourceUrl'] == sourceUrl).toList();
    if (existing.isNotEmpty) return existing.first;
    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(sourceUrl));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) { client.close(); return null; }
      final bytes = await response.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
      client.close();
      if (bytes.isEmpty) return null;
      final dir = await getApplicationDocumentsDirectory();
      final extension = kind == 'gif' ? 'gif' : 'webp';
      final file = File('${dir.path}/imported_${DateTime.now().microsecondsSinceEpoch}.$extension');
      await file.writeAsBytes(bytes, flush: true);
      final item = CreationItem(
        title: title,
        path: file.path,
        kind: kind,
        createdAt: DateTime.now().toIso8601String(),
        previewBytes: previewBytes,
        payload: {'creationMode': kind == 'image' ? 'Regular' : 'Animated', 'mediaKind': kind, 'mediaPath': file.path, 'importedSource': true, 'sourceUrl': sourceUrl, 'bgColor': 0xFFFFFFFF, 'borderEnabled': true, 'borderColor': 0xFFB83C3C, 'borderWidth': 3.0, 'texts': [], 'images': [], 'importedSource': true},
      );
      drafts.insert(0, item);
      await _persist();
      return item;
    } catch (_) { return null; }
  }

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  Future<File?> _storeFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/stickerly_creations.json');
  }

  Future<void> _persist() async {
    try {
      final file = await _storeFile();
      if (file == null) return;
      final data = {
        'created': created.map((e) => _encode(e)).toList(),
        'drafts': drafts.map((e) => _encode(e)).toList(),
      };
      await file.writeAsString(jsonEncode(data));
    } catch (_) {}
  }

  Map<String, dynamic> _encode(CreationItem e) => {
        'id': e.id,
        'title': e.title,
        'path': e.path,
        'kind': e.kind,
        'createdAt': e.createdAt,
        'preview': e.previewBytes == null ? null : base64Encode(e.previewBytes!),
        'payload': e.payload,
      };

  Future<void> _load() async {
    try {
      final file = await _storeFile();
      if (file == null || !await file.exists()) return;
      final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final createdList = data['created'] as List<dynamic>? ?? [];
      for (final item in createdList) {
        final m = Map<String, dynamic>.from(item as Map);
        created.add(CreationItem(
          id: m['id'] as String?,
          title: m['title'] as String? ?? 'Sticker',
          path: m['path'] as String? ?? '',
          kind: m['kind'] as String? ?? 'image',
          createdAt: m['createdAt'] as String? ?? DateTime.now().toIso8601String(),
          previewBytes: m['preview'] == null ? null : base64Decode(m['preview'] as String),
          payload: Map<String, dynamic>.from(m['payload'] as Map? ?? const {}),
        ));
      }
      final draftList = data['drafts'] as List<dynamic>? ?? [];
      for (final item in draftList) {
        final m = Map<String, dynamic>.from(item as Map);
        drafts.add(CreationItem(
          id: m['id'] as String?,
          title: m['title'] as String? ?? 'Draft',
          path: m['path'] as String? ?? '',
          kind: m['kind'] as String? ?? 'image',
          createdAt: m['createdAt'] as String? ?? DateTime.now().toIso8601String(),
          previewBytes: m['preview'] == null ? null : base64Decode(m['preview'] as String),
          payload: Map<String, dynamic>.from(m['payload'] as Map? ?? const {}),
        ));
      }
    } catch (_) {}
  }
  void _toast(String message) => Get.snackbar('Sticker Studio', message, snackPosition: SnackPosition.BOTTOM, margin: const EdgeInsets.all(14), backgroundColor: const Color(0xFF262633), colorText: Colors.white);
  @override void onClose() { promptController.dispose(); super.onClose(); }
}
