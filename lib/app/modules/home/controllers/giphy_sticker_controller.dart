import 'dart:async';
import 'package:get/get.dart';
import '../../../config/giphy_config.dart';
import '../../../data/models/giphy_sticker_model.dart';
import '../../../data/providers/giphy_api_provider.dart';
import '../../../services/giphy_service.dart';

class GiphyStickerController extends GetxController {
  final GiphyService service = GiphyService(GiphyApiProvider());
  final stickers = <GiphyStickerModel>[].obs;
  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final errorMessage = ''.obs;
  final selectedCategory = 'Trending'.obs;
  final query = ''.obs;
  final hasMore = true.obs;
  final totalCount = 0.obs;
  final _seenIds = <String>{};
  final Map<String, Map<int, GiphyPage>> _pageCache = <String, Map<int, GiphyPage>>{};
  Timer? _debounce;
  int _requestVersion = 0;
  int _offset = 0;

  static const Map<String, String> categoryQueries = {
    'Popular': 'popular stickers', 'Funny': 'funny stickers', 'Memes': 'memes stickers',
    'Love': 'love animated stickers', 'Happy': 'happy reaction stickers', 'Sad': 'sad reaction stickers',
    'Angry': 'angry reaction stickers', 'Reactions': 'reaction stickers', 'Hello': 'hello stickers',
    'Goodbye': 'goodbye stickers', 'Thank You': 'thank you stickers', 'Good Morning': 'good morning stickers',
    'Good Night': 'good night stickers', 'Celebration': 'celebration stickers', 'Birthday': 'birthday stickers',
    'Animals': 'animal stickers', 'Cats': 'cute cat stickers', 'Dogs': 'cute dog stickers',
    'Food': 'food stickers', 'Football': 'football reaction stickers', 'Gaming': 'gaming stickers',
    'Anime': 'anime stickers', 'Cartoon': 'cartoon stickers', 'Cute': 'cute animated stickers',
    'Emoji': 'emoji stickers', 'Hearts': 'heart stickers', 'Romantic': 'romantic stickers',
    'Work': 'work stickers', 'School': 'school stickers',
    'Moroccan Memes': 'moroccan memes stickers', 'Darija': 'darija reaction stickers',
    'Moroccan Reactions': 'moroccan reaction stickers', 'Moroccan Funny': 'moroccan funny memes stickers',
    'Morocco Football': 'morocco football stickers', 'Moroccan Life': 'moroccan life stickers',
    'Casablanca': 'casablanca morocco stickers', 'Ramadan': 'ramadan stickers', 'Eid': 'eid mubarak stickers',
    'Moroccan Greetings': 'moroccan greetings stickers',
  };

  static const List<String> generalCategories = [
    'Trending', 'Popular', 'Funny', 'Memes', 'Love', 'Happy', 'Sad', 'Angry', 'Reactions',
    'Hello', 'Goodbye', 'Thank You', 'Good Morning', 'Good Night', 'Celebration', 'Birthday',
    'Animals', 'Cats', 'Dogs', 'Food', 'Football', 'Gaming', 'Anime', 'Cartoon', 'Cute',
    'Emoji', 'Hearts', 'Romantic', 'Work', 'School',
  ];
  static const List<String> moroccanCategories = [
    'Moroccan Memes', 'Darija', 'Moroccan Reactions', 'Moroccan Funny', 'Morocco Football',
    'Moroccan Life', 'Casablanca', 'Ramadan', 'Eid', 'Moroccan Greetings',
  ];

  @override
  void onInit() {
    super.onInit();
    loadInitial();
  }

  void selectCategory(String category) {
    if (selectedCategory.value == category && query.value.isEmpty) return;
    selectedCategory.value = category;
    query.value = '';
    _debounce?.cancel();
    loadInitial();
  }

  void onSearchChanged(String value) {
    query.value = value;
    selectedCategory.value = 'Trending';
    _requestVersion++; // Invalidate an in-flight request immediately while typing.
    _debounce?.cancel();
    _debounce = Timer(GiphyConfig.searchDebounce, () {
      if (value.trim().isEmpty) {
        selectedCategory.value = 'Trending';
        loadInitial();
      } else {
        search(value.trim());
      }
    });
  }

  Future<void> search(String value) async {
    query.value = value;
    selectedCategory.value = 'Trending';
    await _load(reset: true, searchTerm: value);
  }

  Future<void> loadInitial() async {
    await _load(reset: true, searchTerm: _activeSearchTerm);
  }

  Future<void> refresh() {
    final key = _cacheKey(_activeSearchTerm);
    _pageCache.remove(key);
    return loadInitial();
  }

  String _cacheKey(String? term) => term == null ? 'trending' : 'search:${term.toLowerCase()}';

  Future<void> loadMore() async {
    if (isLoading.value || isLoadingMore.value || !hasMore.value) return;
    await _load(reset: false, searchTerm: _activeSearchTerm);
  }

  String? get _activeSearchTerm {
    final typed = query.value.trim();
    if (typed.isNotEmpty) return typed;
    if (selectedCategory.value == 'Trending') return null;
    return categoryQueries[selectedCategory.value] ?? '${selectedCategory.value.toLowerCase()} stickers';
  }

  Future<void> _load({required bool reset, String? searchTerm}) async {
    final version = ++_requestVersion;
    if (reset) {
      isLoading.value = true;
      isLoadingMore.value = false;
      errorMessage.value = '';
      _offset = 0;
      hasMore.value = true;
      _seenIds.clear();
      stickers.clear();
    } else {
      if (!hasMore.value) return;
      isLoadingMore.value = true;
    }
    try {
      final key = _cacheKey(searchTerm);
      final cached = _pageCache[key]?[_offset];
      final page = cached ?? (searchTerm == null
          ? await service.trending(offset: _offset)
          : await service.search(searchTerm.length > 50 ? searchTerm.substring(0, 50) : searchTerm, offset: _offset));
      if (cached == null) {
        _pageCache.putIfAbsent(key, () => <int, GiphyPage>{})[_offset] = page;
        if (_pageCache.length > 20) _pageCache.remove(_pageCache.keys.first);
      }
      if (version != _requestVersion) return;
      for (final sticker in page.stickers) {
        if (_seenIds.add(sticker.id)) stickers.add(sticker);
      }
      totalCount.value = page.totalCount;
      _offset = page.offset + page.count;
      hasMore.value = page.hasMore && page.count > 0;
      if (stickers.isEmpty) errorMessage.value = 'No stickers found. Try another keyword.';
    } catch (error) {
      if (version != _requestVersion) return;
      errorMessage.value = error.toString();
    } finally {
      if (version == _requestVersion) {
        isLoading.value = false;
        isLoadingMore.value = false;
      }
    }
  }

  final Set<String> _viewTrackedIds = <String>{};

  final Map<String, String> _discoveryPreviewCache = <String, String>{};

  /// Returns a single preview image URL for a discovery category query.
  Future<String?> discoveryPreview(String query) async {
    final cached = _discoveryPreviewCache[query];
    if (cached != null) return cached;
    try {
      final page = await service.search(query, offset: 0);
      if (page.stickers.isEmpty) return null;
      final url = page.stickers.first.previewUrl;
      if (url.isEmpty) return null;
      _discoveryPreviewCache[query] = url;
      return url;
    } catch (_) {
      return null;
    }
  }

  Future<void> trackVisible(GiphyStickerModel sticker) async {
    if (!_viewTrackedIds.add(sticker.id)) return;
    await service.trackView(sticker);
  }

  GiphyStickerModel? findById(String? id) {
    if (id == null) return null;
    for (final sticker in stickers) { if (sticker.id == id) return sticker; }
    return null;
  }

  Future<void> trackTap(GiphyStickerModel sticker) => service.trackClick(sticker);
  Future<void> trackSend(GiphyStickerModel sticker) => service.trackSend(sticker);

  @override
  void onClose() {
    _debounce?.cancel();
    _requestVersion++;
    service.dispose();
    super.onClose();
  }
}
