import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'giphy_sticker_controller.dart';

class HomeController extends GetxController {
  final selectedCategory = 'Trending'.obs;
  final searchText = ''.obs;
  final isSearchFocused = false.obs;
  final searchTextController = TextEditingController();
  final searchFocusNode = FocusNode();

  // The discovery circles use live GIPHY search previews, not unrelated
  // hard-coded Tenor GIFs. The query is also used when the circle is tapped.
  final categoryDiscoveries = const [
    ('Funny', 'funny reaction stickers'),
    ('Memes', 'meme stickers'),
    ('Characters', 'cute cartoon character stickers'),
    ('Cute', 'cute animated stickers'),
    ('Reactions', 'reaction stickers'),
  ];
  final banners = const [
    ('Create epic scenes with AI', 'Try creative tools and make stickers that stand out', 'https://media1.tenor.com/m/6QAKoGz-gRMAAAAd/its-cyber-monday-dog.gif'),
    ('Make every chat expressive', 'Discover animated reactions for every mood', 'https://media1.tenor.com/m/WxbALsyxywcAAAAd/cyber-monday.gif'),
    ('Find your next favorite', 'Explore fresh sticker packs from creators', 'https://media1.tenor.com/m/rtIvqfSa9qsAAAAd/reaction-love.gif'),
  ];
  final suggestions = const [
    'Love stickers', 'Funny stickers', 'Moroccan memes', 'Darija reaction',
    'Cute cat stickers', 'Football reaction stickers', 'Good morning stickers',
  ];

  List<String> get categories => GiphyStickerController.generalCategories;

  @override
  void onInit() {
    super.onInit();
    searchFocusNode.addListener(() => isSearchFocused.value = searchFocusNode.hasFocus);
  }

  void selectCategory(String value) {
    selectedCategory.value = value;
    clearSearch(updateApi: false);
    Get.find<GiphyStickerController>().selectCategory(value);
  }

  void selectDiscovery(String name) {
    final item = categoryDiscoveries.firstWhere(
      (entry) => entry.$1 == name,
      orElse: () => (name, '$name stickers'),
    );
    setSearch(item.$2);
  }

  void setSearch(String value) {
    searchText.value = value;
    selectedCategory.value = 'Trending';
    Get.find<GiphyStickerController>().onSearchChanged(value);
  }

  void setFocus(bool value) {
    isSearchFocused.value = value;
    if (value) { searchFocusNode.requestFocus(); } else { searchFocusNode.unfocus(); }
  }

  void chooseSuggestion(String value) {
    searchTextController.text = value;
    setSearch(value);
    setFocus(false);
  }

  void clearSearch({bool updateApi = true}) {
    searchTextController.clear();
    searchText.value = '';
    if (updateApi) Get.find<GiphyStickerController>().onSearchChanged('');
  }

  List<String> get searchSuggestions {
    final query = searchText.value.trim().toLowerCase();
    if (query.isEmpty) return suggestions.take(5).toList();
    final matches = suggestions.where((s) => s.toLowerCase().contains(query)).take(5).toList();
    return matches.isEmpty ? <String>[] : matches;
  }

  @override
  void onClose() {
    searchTextController.dispose();
    searchFocusNode.dispose();
    super.onClose();
  }
}
