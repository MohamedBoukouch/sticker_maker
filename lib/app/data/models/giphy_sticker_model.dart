import '../../modules/home/models/sticker_model.dart';

class GiphyStickerModel {
  const GiphyStickerModel({
    required this.id,
    required this.title,
    required this.previewUrl,
    required this.originalUrl,
    required this.whatsappUrl,
    this.username,
    this.width,
    this.height,
    this.duration,
    this.rating,
    this.formats = const <String>[],
    this.analyticsOnLoad,
    this.analyticsOnClick,
    this.analyticsOnSend,
  });

  final String id;
  final String title;
  final String previewUrl;
  final String originalUrl;
  final String whatsappUrl;
  final String? username;
  final int? width;
  final int? height;
  final double? duration;
  final String? rating;
  final List<String> formats;
  final String? analyticsOnLoad;
  final String? analyticsOnClick;
  final String? analyticsOnSend;

  factory GiphyStickerModel.fromJson(Map<String, dynamic> json) {
    final images = json['images'] is Map
        ? Map<String, dynamic>.from(json['images'] as Map)
        : <String, dynamic>{};
    Map<String, dynamic> rendition(String key) {
      final value = images[key];
      return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
    }

    String urlOf(Map<String, dynamic> value) => (value['url'] as String?)?.trim() ?? '';
    final webpKeys = <String>[
      'fixed_width_small.webp', 'fixed_width.webp', 'downsized.webp', 'original.webp',
      'fixed_width_small', 'fixed_width', 'downsized', 'original',
    ];
    String webpUrl = '';
    String preview = '';
    final formats = <String>{};
    for (final key in webpKeys) {
      final value = rendition(key);
      final url = urlOf(value);
      if (url.isNotEmpty) {
        final format = (value['format'] as String?) ?? (key.endsWith('.webp') ? 'webp' : '');
        if (url.toLowerCase().contains('.webp') || key.endsWith('.webp')) {
          webpUrl = url;
          formats.add('webp');
          preview = preview.isEmpty ? url : preview;
          break;
        }
        if (format.toLowerCase() == 'webp') {
          webpUrl = url;
          formats.add('webp');
          preview = preview.isEmpty ? url : preview;
          break;
        }
      }
    }
    for (final key in <String>['fixed_width_small', 'fixed_width', 'preview_gif', 'original']) {
      final value = rendition(key);
      final url = urlOf(value);
      if (url.isEmpty) continue;
      final format = (value['format'] as String?) ?? '';
      if (format.isNotEmpty) formats.add(format.toLowerCase());
      if (preview.isEmpty) preview = url;
      if (key == 'original') break;
    }
    final original = urlOf(rendition('original'));
    final chosenOriginal = original.isNotEmpty ? original : (webpUrl.isNotEmpty ? webpUrl : preview);
    final analytics = json['analytics'] is Map
        ? Map<String, dynamic>.from(json['analytics'] as Map)
        : <String, dynamic>{};
    String? analyticsUrl(String key) {
      final item = analytics[key];
      if (item is Map) return item['url'] as String?;
      return null;
    }
    final originalData = rendition('original');
    return GiphyStickerModel(
      id: json['id']?.toString() ?? '',
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? (json['title'] as String).trim()
          : 'GIPHY sticker',
      username: json['username'] as String?,
      previewUrl: preview,
      originalUrl: chosenOriginal,
      whatsappUrl: webpUrl.isNotEmpty ? webpUrl : chosenOriginal,
      width: int.tryParse((originalData['width'] ?? '').toString()),
      height: int.tryParse((originalData['height'] ?? '').toString()),
      duration: double.tryParse((originalData['duration'] ?? '').toString()),
      rating: json['rating'] as String?,
      formats: formats.toList(),
      analyticsOnLoad: analyticsUrl('onload'),
      analyticsOnClick: analyticsUrl('onclick'),
      analyticsOnSend: analyticsUrl('onsent'),
    );
  }

  StickerModel toSticker() => StickerModel(
        imageUrl: previewUrl,
        label: title,
        giphyId: id,
        originalUrl: originalUrl,
        whatsappUrl: whatsappUrl,
        username: username,
        width: width,
        height: height,
        duration: duration,
        rating: rating,
        formats: formats,
        analyticsOnLoad: analyticsOnLoad,
        analyticsOnClick: analyticsOnClick,
        analyticsOnSend: analyticsOnSend,
      );
}
