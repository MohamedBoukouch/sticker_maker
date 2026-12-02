import 'package:get/get.dart';
import '../../routes/app_pages.dart';
class NavigationController extends GetxController {
  final selectedIndex = 0.obs;
  void goTo(int index) {
    if (index < 0 || index > 2 || selectedIndex.value == index) return;
    selectedIndex.value = index;
    switch (index) {
      case 0: Get.offAllNamed(AppRoutes.home); break;
      case 1: Get.offAllNamed(AppRoutes.create); break;
      case 2: Get.offAllNamed(AppRoutes.history); break;
    }
  }
}
