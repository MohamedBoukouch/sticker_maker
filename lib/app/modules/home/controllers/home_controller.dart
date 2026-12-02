import "package:flutter/material.dart";
import 'package:get/get.dart';
import '../models/sticker_model.dart';

class HomeController extends GetxController {
  final selectedCategory = 'For You'.obs;
  final searchText = ''.obs;
  final isSearchFocused = false.obs;
  final searchTextController = TextEditingController();
  final searchFocusNode = FocusNode();
  @override
  void onInit() {
    super.onInit();
    searchFocusNode.addListener(
      () => isSearchFocused.value = searchFocusNode.hasFocus,
    );
  }

  @override
  void onClose() {
    searchTextController.dispose();
    searchFocusNode.dispose();
    super.onClose();
  }

  final categories = const [
    'For You',
    'Creator',
    'Trending',
    'Following',
    'PLUS',
    'Love',
    'Meme',
  ];
  final categoryDiscoveries = const [
    (
      'AI Magic',
      'https://media1.tenor.com/m/6QAKoGz-gRMAAAAd/its-cyber-monday-dog.gif',
    ),
    ('Meme', 'https://media1.tenor.com/m/WxbALsyxywcAAAAd/cyber-monday.gif'),
    (
      'Characters',
      'https://media1.tenor.com/m/rtIvqfSa9qsAAAAd/reaction-love.gif',
    ),
    ('Baby', 'https://media1.tenor.com/m/XBTGeoy_cpIAAAAd/reaction-love.gif'),
    (
      'Give Feedback',
      'https://media1.tenor.com/m/WxbALsyxywcAAAAd/cyber-monday.gif',
    ),
  ];
  final banners = const [
    (
      'Create epic scenes with AI',
      'Try creative tools and make stickers that stand out',
      'https://media1.tenor.com/m/6QAKoGz-gRMAAAAd/its-cyber-monday-dog.gif',
    ),
    (
      'Make every chat expressive',
      'Discover animated reactions for every mood',
      'https://media1.tenor.com/m/WxbALsyxywcAAAAd/cyber-monday.gif',
    ),
    (
      'Find your next favorite',
      'Explore fresh sticker packs from creators',
      'https://media1.tenor.com/m/rtIvqfSa9qsAAAAd/reaction-love.gif',
    ),
  ];
  static const _love =
      'https://media1.tenor.com/m/XBTGeoy_cpIAAAAd/reaction-love.gif';
  static const _cute =
      'https://media1.tenor.com/m/rtIvqfSa9qsAAAAd/reaction-love.gif';
  static const _funny =
      'https://media1.tenor.com/m/WxbALsyxywcAAAAd/cyber-monday.gif';
  static const _dog =
      'https://media1.tenor.com/m/6QAKoGz-gRMAAAAd/its-cyber-monday-dog.gif';
  final sections = const <StickerCategoryModel>[
    StickerCategoryModel(
      name: 'Love',
      imageUrl: _love,
      stickers: [
        StickerModel(imageUrl: _love, label: 'Love reaction'),
        StickerModel(imageUrl: _cute, label: 'Cute love'),
        StickerModel(imageUrl: _love, label: 'Heart eyes'),
        StickerModel(imageUrl: _cute, label: 'Adorable'),
        StickerModel(imageUrl: _love, label: 'Sweet'),
        StickerModel(imageUrl: _cute, label: 'Love cat'),
        StickerModel(imageUrl: _love, label: 'Romantic'),
        StickerModel(imageUrl: _cute, label: 'Affection'),
        StickerModel(imageUrl: _love, label: 'Hug'),
        StickerModel(imageUrl: _cute, label: 'Kiss'),
      ],
    ),
    StickerCategoryModel(
      name: 'Humor',
      imageUrl: _funny,
      stickers: [
        StickerModel(imageUrl: _dog, label: 'Typing dog'),
        StickerModel(imageUrl: _funny, label: 'Workaholic cat'),
        StickerModel(imageUrl: _dog, label: 'Happy dog'),
        StickerModel(imageUrl: _funny, label: 'Funny cat'),
        StickerModel(imageUrl: _dog, label: 'Cyber Monday'),
        StickerModel(imageUrl: _funny, label: 'Funny reaction'),
        StickerModel(imageUrl: _dog, label: 'Busy'),
        StickerModel(imageUrl: _funny, label: 'Laughing'),
        StickerModel(imageUrl: _dog, label: 'Online'),
        StickerModel(imageUrl: _funny, label: 'Weekend'),
      ],
    ),
    StickerCategoryModel(
      name: 'Memes',
      imageUrl: _dog,
      stickers: [
        StickerModel(imageUrl: _dog, label: 'Typing meme'),
        StickerModel(imageUrl: _funny, label: 'Work meme'),
        StickerModel(imageUrl: _dog, label: 'Dog meme'),
        StickerModel(imageUrl: _funny, label: 'Cat meme'),
        StickerModel(imageUrl: _dog, label: 'Cyber meme'),
        StickerModel(imageUrl: _funny, label: 'Reaction meme'),
        StickerModel(imageUrl: _dog, label: 'Monday'),
        StickerModel(imageUrl: _funny, label: 'Mood'),
        StickerModel(imageUrl: _dog, label: 'Deal'),
        StickerModel(imageUrl: _funny, label: 'LOL'),
      ],
    ),
    StickerCategoryModel(
      name: 'Reactions',
      imageUrl: _cute,
      stickers: [
        StickerModel(imageUrl: _cute, label: 'Cute reaction'),
        StickerModel(imageUrl: _love, label: 'Love reaction'),
        StickerModel(imageUrl: _dog, label: 'Happy'),
        StickerModel(imageUrl: _funny, label: 'Wow'),
        StickerModel(imageUrl: _cute, label: 'Aww'),
        StickerModel(imageUrl: _love, label: 'Heart'),
        StickerModel(imageUrl: _funny, label: 'Funny'),
        StickerModel(imageUrl: _dog, label: 'Surprise'),
        StickerModel(imageUrl: _cute, label: 'Sweet'),
        StickerModel(imageUrl: _love, label: 'Adore'),
      ],
    ),
    StickerCategoryModel(
      name: 'Cute',
      imageUrl: _cute,
      stickers: [
        StickerModel(imageUrl: _cute, label: 'Cute cat'),
        StickerModel(imageUrl: _love, label: 'Sweet'),
        StickerModel(imageUrl: _cute, label: 'Lovely'),
        StickerModel(imageUrl: _dog, label: 'Cute dog'),
        StickerModel(imageUrl: _love, label: 'Love'),
        StickerModel(imageUrl: _cute, label: 'Kitten'),
        StickerModel(imageUrl: _dog, label: 'Puppy'),
        StickerModel(imageUrl: _love, label: 'Heart'),
        StickerModel(imageUrl: _cute, label: 'Aww'),
        StickerModel(imageUrl: _dog, label: 'Happy'),
      ],
    ),
  ];
  final packs = const <StickerPackModel>[
    StickerPackModel(
      title: 'Cyber Monday mood',
      creator: 'Tenor picks',
      downloads: 'Trending GIFs',
      age: 'Today',
      plus: true,
      stickers: [
        StickerModel(imageUrl: _dog, label: 'Typing dog'),
        StickerModel(imageUrl: _funny, label: 'Workaholic cat'),
        StickerModel(imageUrl: _dog, label: 'Cyber Monday'),
        StickerModel(imageUrl: _funny, label: 'Laptop cat'),
        StickerModel(imageUrl: _dog, label: 'Happy dog'),
      ],
    ),
    StickerPackModel(
      title: 'Cute reactions',
      creator: 'TaSticker picks',
      downloads: 'Popular reactions',
      age: 'New',
      stickers: [
        StickerModel(imageUrl: _cute, label: 'Cute cat'),
        StickerModel(imageUrl: _love, label: 'Heart character'),
        StickerModel(imageUrl: _cute, label: 'Sweet cat'),
        StickerModel(imageUrl: _love, label: 'Love'),
        StickerModel(imageUrl: _cute, label: 'Aww'),
      ],
    ),
  ];
  final suggestions = const [
    'Love stickers',
    'Funny stickers',
    'Memes',
    'Cute reactions',
    'Typing dog',
    'Cyber Monday',
    'Cat GIFs',
    'Animated stickers',
  ];
  void selectCategory(String value) {
    selectedCategory.value = value;
    clearSearch();
  }

  void selectDiscovery(String name) {
    switch (name) {
      case 'AI Magic':
        selectedCategory.value = 'Trending';
        clearSearch();
        break;
      case 'Meme':
        setSearch('Meme');
        break;
      case 'Characters':
      case 'Baby':
        setSearch('Cute');
        break;
      case 'Give Feedback':
        setSearch('Reactions');
        break;
      default:
        setSearch(name);
    }
  }

  void setSearch(String value) {
    searchText.value = value;
    selectedCategory.value = 'For You';
  }

  void setFocus(bool value) {
    isSearchFocused.value = value;
    if (value) {
      searchFocusNode.requestFocus();
    } else {
      searchFocusNode.unfocus();
    }
  }

  void chooseSuggestion(String value) {
    searchTextController.text = value;
    searchText.value = value;
    setFocus(false);
  }

  void clearSearch() {
    searchTextController.clear();
    searchText.value = '';
  }

  List<String> get searchSuggestions {
    final query = searchText.value.trim().toLowerCase();
    if (query.isEmpty) return suggestions.take(5).toList();
    return suggestions
        .where((s) => s.toLowerCase().contains(query))
        .take(5)
        .toList();
  }

  List<StickerCategoryModel> get visibleSections {
    final query = searchText.value.trim().toLowerCase();
    if (query.isNotEmpty) {
      final terms = query
          .split(RegExp(r'\s+'))
          .where((term) => term.isNotEmpty)
          .toList();
      return sections.where((section) {
        return terms.any((term) {
          final inTitle = section.name.toLowerCase().contains(term);
          final inStickerLabels = section.stickers.any(
            (sticker) => sticker.label.toLowerCase().contains(term),
          );
          return inTitle || inStickerLabels;
        });
      }).toList();
    }
    if (selectedCategory.value == 'For You' ||
        selectedCategory.value == 'Trending') {
      return sections;
    }
    final match = selectedCategory.value.toLowerCase();
    return sections
        .where((section) => section.name.toLowerCase() == match)
        .toList();
  }

  List<StickerPackModel> get visiblePacks {
    final query = searchText.value.trim().toLowerCase();
    if (query.isEmpty &&
        (selectedCategory.value == 'For You' ||
            selectedCategory.value == 'Trending'))
      return packs;
    if (query.isEmpty) return packs;
    return packs
        .where(
          (pack) =>
              pack.title.toLowerCase().contains(query) ||
              pack.creator.toLowerCase().contains(query) ||
              pack.stickers.any(
                (sticker) => sticker.label.toLowerCase().contains(query),
              ),
        )
        .toList();
  }
}
