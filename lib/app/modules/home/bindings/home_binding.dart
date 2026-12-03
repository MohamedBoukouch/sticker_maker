import 'package:get/get.dart';
import '../../../core/controllers/navigation_controller.dart';
import '../controllers/home_controller.dart';
import '../controllers/giphy_sticker_controller.dart';
import '../controllers/sticker_history_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<NavigationController>()) Get.put<NavigationController>(NavigationController(), permanent: true);
    if (!Get.isRegistered<StickerHistoryController>()) Get.put<StickerHistoryController>(StickerHistoryController(), permanent: true);
    Get.lazyPut<GiphyStickerController>(() => GiphyStickerController());
    Get.lazyPut<HomeController>(() => HomeController());
  }
}
