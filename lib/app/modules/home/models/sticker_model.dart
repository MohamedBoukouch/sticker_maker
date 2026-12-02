import 'dart:typed_data';

class StickerModel {
  const StickerModel({required this.imageUrl, required this.label, this.color = 0xFFF2F1F7, this.previewBytes});
  final String imageUrl;
  final String label;
  final int color;
  final Uint8List? previewBytes;
}


class StickerCategoryModel {
  const StickerCategoryModel({required this.name, required this.imageUrl, required this.stickers});
  final String name, imageUrl;
  final List<StickerModel> stickers;
}
class StickerPackModel {
  const StickerPackModel({required this.title, required this.creator, required this.downloads, required this.age, required this.stickers, this.plus = false});
  final String title, creator, downloads, age;
  final List<StickerModel> stickers;
  final bool plus;
}
