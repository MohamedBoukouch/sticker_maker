import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

class StickerTextLayer {
  StickerTextLayer(this.text, {this.color = Colors.black, this.size = 30, this.offset = Offset.zero, this.animation = 'None'});
  String text;
  Color color;
  double size;
  Offset offset;
  String animation;
}
class StickerImageLayer {
  StickerImageLayer(this.bytes, {this.offset = Offset.zero, this.size = 120, this.animation = 'None'});
  Uint8List bytes;
  Offset offset;
  double size;
  String animation;
}

class StickerEditorController extends GetxController {
  final picker = ImagePicker();
  final mediaKind = 'canvas'.obs; // canvas, image, gif, video
  final creationMode = 'Regular'.obs;
  final mediaPath = ''.obs;
  final imageBytes = Rxn<Uint8List>();
  final bgColor = const Color(0xFFFFFFFF).obs;
  final borderEnabled = true.obs;
  final borderColor = const Color(0xFFB83C3C).obs;
  final borderWidth = 3.0.obs;
  final textLayers = <StickerTextLayer>[].obs;
  final imageLayers = <StickerImageLayer>[].obs;
  final selectedLayerIndex = (-1).obs;
  final selectedLayerType = 'none'.obs;
  final isLoading = false.obs;
  final importedSource = false.obs;
  final importedSourceUrl = ''.obs;
  bool get hasMedia => mediaPath.value.isNotEmpty || imageBytes.value != null;

  Future<void> pickImage() async {
    isLoading.value = true;
    try {
      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
      if (picked == null) return;
      imageBytes.value = await picked.readAsBytes();
      mediaPath.value = picked.path;
      mediaKind.value = 'image';
      importedSource.value = false;
      importedSourceUrl.value = '';
      textLayers.clear(); imageLayers.clear();
    } finally {
      isLoading.value = false;
    }
  }
  Future<void> pickGif() async {
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
    if (picked == null) return;
    if (!picked.path.toLowerCase().endsWith('.gif')) {
      Get.snackbar('GIF selection', 'Choose a GIF file to use in animated sticker mode.', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    imageBytes.value = await picked.readAsBytes(); mediaPath.value = picked.path; mediaKind.value = 'gif'; importedSource.value = false; importedSourceUrl.value = '';
    textLayers.clear(); imageLayers.clear();
  }
  Future<void> pickVideo() async {
    isLoading.value = true;
    try {
      final picked = await picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 10));
      if (picked == null) return;
      mediaPath.value = picked.path; imageBytes.value = null; mediaKind.value = 'video'; importedSource.value = false; importedSourceUrl.value = '';
      importedSourceUrl.value = '';
      textLayers.clear(); imageLayers.clear();
    } finally {
      isLoading.value = false;
    }
  }
  Future<void> addImageLayer() async {
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 100);
    if (picked == null) return;
    imageLayers.add(StickerImageLayer(await picked.readAsBytes()));
    selectedLayerType.value = 'image'; selectedLayerIndex.value = imageLayers.length - 1;
  }
  void addText(String text, {Color color = Colors.black, double size = 30}) {
    if (text.trim().isEmpty) return;
    textLayers.add(StickerTextLayer(text.trim(), color: color, size: size));
    selectedLayerType.value = 'text'; selectedLayerIndex.value = textLayers.length - 1;
  }
  void moveText(int index, Offset delta) { if (index < 0 || index >= textLayers.length) return; textLayers[index].offset += delta; textLayers.refresh(); }
  void moveImage(int index, Offset delta) { if (index < 0 || index >= imageLayers.length) return; imageLayers[index].offset += delta; imageLayers.refresh(); }
  void setImageSize(int index, double size) { if (index < 0 || index >= imageLayers.length) return; imageLayers[index].size = size; imageLayers.refresh(); }
  void updateText(int index, String value) { if (index < 0 || index >= textLayers.length || value.trim().isEmpty) return; textLayers[index].text = value.trim(); textLayers.refresh(); }
  void setTextColor(int index, Color color) { if (index < 0 || index >= textLayers.length) return; textLayers[index].color = color; textLayers.refresh(); }
  void setTextSize(int index, double size) { if (index < 0 || index >= textLayers.length) return; textLayers[index].size = size; textLayers.refresh(); }
  void setTextAnimation(int index, String value) { if (index < 0 || index >= textLayers.length) return; textLayers[index].animation = value; textLayers.refresh(); }
  void setImageAnimation(int index, String value) { if (index < 0 || index >= imageLayers.length) return; imageLayers[index].animation = value; imageLayers.refresh(); }
  void removeText(int index) { if (index < 0 || index >= textLayers.length) return; textLayers.removeAt(index); selectedLayerIndex.value = -1; }
  void removeImage(int index) { if (index < 0 || index >= imageLayers.length) return; imageLayers.removeAt(index); selectedLayerIndex.value = -1; }
  void resetEditor() { importedSource.value = false; importedSourceUrl.value = ''; borderEnabled.value = true; borderColor.value = const Color(0xFFB83C3C); borderWidth.value = 3.0; creationMode.value = 'Regular'; mediaKind.value = 'canvas'; mediaPath.value = ''; imageBytes.value = null; bgColor.value = const Color(0xFFFFFFFF); textLayers.clear(); imageLayers.clear(); selectedLayerIndex.value = -1; selectedLayerType.value = 'none'; }
  Future<void> restoreDraft(Map<String, dynamic> payload) async {
    creationMode.value = payload['creationMode'] as String? ?? 'Regular';
    mediaKind.value = payload['mediaKind'] as String? ?? 'canvas';
    mediaPath.value = payload['mediaPath'] as String? ?? '';
    importedSource.value = payload['importedSource'] as bool? ?? false;
    importedSourceUrl.value = payload['sourceUrl'] as String? ?? '';
    bgColor.value = Color((payload['bgColor'] as int?) ?? 0xFFFFFFFF);
    borderEnabled.value = payload['borderEnabled'] as bool? ?? true;
    borderColor.value = Color((payload['borderColor'] as int?) ?? 0xFFB83C3C);
    borderWidth.value = (payload['borderWidth'] as num? ?? 3).toDouble().clamp(0.5, 12.0);
    final base = payload['baseImage'] as String?;
    imageBytes.value = base == null ? null : base64Decode(base);
    if (base == null && importedSource.value && mediaKind.value != 'video' && mediaPath.value.isNotEmpty) {
      try { imageBytes.value = await File(mediaPath.value).readAsBytes(); } catch (_) {}
    }
    textLayers.clear(); imageLayers.clear();
    final texts = payload['texts'] as List<dynamic>? ?? [];
    for (final item in texts) {
      final m = Map<String, dynamic>.from(item as Map);
      textLayers.add(StickerTextLayer(m['text'] as String? ?? '', color: Color(m['color'] as int? ?? 0xFF000000), size: (m['size'] as num? ?? 28).toDouble(), offset: Offset((m['dx'] as num? ?? 0).toDouble(), (m['dy'] as num? ?? 0).toDouble()), animation: m['animation'] as String? ?? 'None'));
    }
    final images = payload['images'] as List<dynamic>? ?? [];
    for (final item in images) {
      final m = Map<String, dynamic>.from(item as Map);
      imageLayers.add(StickerImageLayer(base64Decode(m['bytes'] as String), size: (m['size'] as num? ?? 120).toDouble(), offset: Offset((m['dx'] as num? ?? 0).toDouble(), (m['dy'] as num? ?? 0).toDouble()), animation: m['animation'] as String? ?? 'None'));
    }
  }
  Map<String, dynamic> serializeDraft() => {
    'creationMode': creationMode.value, 'mediaKind': mediaKind.value, 'mediaPath': mediaPath.value, 'importedSource': importedSource.value, 'sourceUrl': importedSourceUrl.value, 'bgColor': bgColor.value.value,
    'borderEnabled': borderEnabled.value, 'borderColor': borderColor.value.value, 'borderWidth': borderWidth.value,
    'baseImage': imageBytes.value == null || importedSource.value ? null : base64Encode(imageBytes.value!),
    'texts': textLayers.map((l) => {'text': l.text, 'color': l.color.value, 'size': l.size, 'dx': l.offset.dx, 'dy': l.offset.dy, 'animation': l.animation}).toList(),
    'images': imageLayers.map((l) => {'bytes': base64Encode(l.bytes), 'size': l.size, 'dx': l.offset.dx, 'dy': l.offset.dy, 'animation': l.animation}).toList(),
  };
  Future<void> loadPathImage(String path) async { if (path.isEmpty || path == 'blank-canvas') return; try { imageBytes.value = await File(path).readAsBytes(); mediaPath.value = path; mediaKind.value = 'image'; } catch (_) {} }
  void setBackground(Color color) => bgColor.value = color;
  void setBorderEnabled(bool enabled) => borderEnabled.value = enabled;
  void setBorderColor(Color color) => borderColor.value = color;
  void setBorderWidth(double width) => borderWidth.value = width.clamp(0.5, 12.0);
}
