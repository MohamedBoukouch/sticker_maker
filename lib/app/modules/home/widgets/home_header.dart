import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_theme.dart';
import '../controllers/home_controller.dart';

class HomeHeader extends GetView<HomeController> {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Obx(() {
        final focused = controller.isSearchFocused.value;
        final suggestions = controller.searchSuggestions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (!focused) ...[
                  const Text(
                    'TaSticker',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.6,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.purple, width: 1.4),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.purple.withValues(alpha: .08),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.sentiment_satisfied_alt_rounded,
                          color: AppTheme.purple,
                          size: 23,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: controller.searchTextController,
                            focusNode: controller.searchFocusNode,
                            onTap: () => controller.setFocus(true),
                            onChanged: controller.setSearch,
                            onSubmitted: (_) => controller.setFocus(false),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              hintText: 'Search stickers, GIFs...',
                              hintStyle: TextStyle(
                                color: Color(0xFF9695A1),
                                fontSize: 15,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        if (controller.searchText.value.isNotEmpty)
                          IconButton(
                            onPressed: controller.clearSearch,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Color(0xFF8C8A98),
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 30,
                              minHeight: 30,
                            ),
                          ),
                        const Icon(
                          Icons.search_rounded,
                          color: AppTheme.purple,
                          size: 25,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (focused && suggestions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEAE8F2)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: suggestions
                        .map(
                          (suggestion) => ListTile(
                            dense: true,
                            leading: const Icon(
                              Icons.search,
                              color: AppTheme.purple,
                              size: 20,
                            ),
                            title: Text(suggestion),
                            onTap: () =>
                                controller.chooseSuggestion(suggestion),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            if (focused)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => controller.setFocus(false),
                  child: const Text('Cancel'),
                ),
              ),
          ],
        );
      }),
    );
  }
}
