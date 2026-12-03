import '../data/models/giphy_sticker_model.dart';
import '../data/providers/giphy_api_provider.dart';

class GiphyService {
  GiphyService(this.provider);
  final GiphyApiProvider provider;
  Future<GiphyPage> trending({int offset = 0}) => provider.trending(offset: offset);
  Future<GiphyPage> search(String query, {int offset = 0}) => provider.search(query, offset: offset);
  Future<void> trackView(GiphyStickerModel sticker) => provider.track(sticker.analyticsOnLoad);
  Future<void> trackClick(GiphyStickerModel sticker) => provider.track(sticker.analyticsOnClick);
  Future<void> trackSend(GiphyStickerModel sticker) => provider.track(sticker.analyticsOnSend);
  void dispose() => provider.close();
}
