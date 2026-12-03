import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../../config/giphy_config.dart';
import '../models/giphy_sticker_model.dart';

class GiphyApiException implements Exception {
  const GiphyApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class GiphyPage {
  const GiphyPage({required this.stickers, required this.totalCount, required this.offset, required this.count});
  final List<GiphyStickerModel> stickers;
  final int totalCount;
  final int offset;
  final int count;
  bool get hasMore => offset + count < totalCount && offset + count < 5000;
}

class GiphyApiProvider {
  final HttpClient _client = HttpClient()..connectionTimeout = GiphyConfig.requestTimeout;

  Future<GiphyPage> trending({int offset = 0, int limit = GiphyConfig.defaultLimit}) =>
      _get('/trending', offset: offset, limit: limit);

  Future<GiphyPage> search(String query, {int offset = 0, int limit = GiphyConfig.defaultLimit}) =>
      _get('/search', query: query, offset: offset, limit: limit);

  Future<GiphyPage> _get(String path, {String? query, required int offset, required int limit}) async {
    if (GiphyConfig.apiKey == 'YOUR_GIPHY_API_KEY' || GiphyConfig.apiKey.trim().isEmpty) {
      throw const GiphyApiException('Add your GIPHY API key in app/config/giphy_config.dart.');
    }
    final params = <String, String>{
      'api_key': GiphyConfig.apiKey,
      'limit': limit.clamp(1, 50).toString(),
      'offset': offset.clamp(0, 4999).toString(),
      'rating': GiphyConfig.rating,
    };
    if (query != null) params['q'] = query;
    final uri = Uri.parse('${GiphyConfig.baseUrl}$path').replace(queryParameters: params);
    try {
      final request = await _client.getUrl(uri).timeout(GiphyConfig.requestTimeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(GiphyConfig.requestTimeout);
      final body = await response.transform(utf8.decoder).join().timeout(GiphyConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = switch (response.statusCode) {
          401 => 'GIPHY rejected the API key (401). Check your key.',
          403 => 'GIPHY access is forbidden (403). Check your API key permissions.',
          429 => 'GIPHY rate limit reached. Please wait before trying again.',
          400 => 'GIPHY could not understand this request (400).',
          _ => 'GIPHY server error (${response.statusCode}). Try again later.',
        };
        throw GiphyApiException(message, statusCode: response.statusCode);
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) throw const FormatException('Invalid GIPHY response.');
      final rawData = decoded['data'];
      if (rawData is! List) throw const FormatException('GIPHY response has no sticker list.');
      final meta = decoded['pagination'] is Map
          ? Map<String, dynamic>.from(decoded['pagination'] as Map)
          : <String, dynamic>{};
      final stickers = <GiphyStickerModel>[];
      for (final item in rawData) {
        if (item is! Map) continue;
        try {
          final sticker = GiphyStickerModel.fromJson(Map<String, dynamic>.from(item));
          if (sticker.id.isNotEmpty && sticker.previewUrl.isNotEmpty) stickers.add(sticker);
        } catch (_) {
          // Ignore one malformed item rather than failing the complete feed.
        }
      }
      return GiphyPage(
        stickers: stickers,
        totalCount: int.tryParse('${meta['total_count'] ?? 0}') ?? 0,
        offset: int.tryParse('${meta['offset'] ?? offset}') ?? offset,
        count: int.tryParse('${meta['count'] ?? stickers.length}') ?? stickers.length,
      );
    } on GiphyApiException {
      rethrow;
    } on TimeoutException {
      throw const GiphyApiException('GIPHY request timed out. Check your connection.');
    } on SocketException {
      throw const GiphyApiException('No internet connection. Please try again.');
    } on FormatException {
      throw const GiphyApiException('GIPHY returned an invalid response.');
    } catch (_) {
      throw const GiphyApiException('Could not load stickers. Please try again.');
    }
  }

  Future<void> track(String? url) async {
    if (url == null || url.isEmpty) return;
    try {
      final request = await _client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 8));
      final response = await request.close().timeout(const Duration(seconds: 8));
      await response.drain<void>();
    } catch (_) {
      // Analytics must never block the sticker experience.
    }
  }

  void close() => _client.close(force: true);
}
