import 'package:get/get.dart';
import '../core/controllers/navigation_controller.dart';
import '../modules/home/bindings/home_binding.dart';
import '../modules/home/controllers/sticker_history_controller.dart';
import '../modules/home/views/home_view.dart';
import '../modules/create/views/create_view.dart';
import '../modules/create/bindings/create_binding.dart';
import '../modules/history/views/history_view.dart';
import '../modules/splash/views/splash_view.dart';
part 'app_routes.dart';
class AppPages {
 AppPages._();
 static const initial=AppRoutes.splash;
 static final routes=<GetPage<dynamic>>[
  GetPage(name:AppRoutes.splash,page:()=>const SplashView(),binding:BindingsBuilder(() { if(!Get.isRegistered<NavigationController>()) Get.put<NavigationController>(NavigationController(),permanent:true); if(!Get.isRegistered<StickerHistoryController>()) Get.put<StickerHistoryController>(StickerHistoryController(),permanent:true); })),
  GetPage(name:AppRoutes.home,page:()=>const HomeView(),binding:HomeBinding()),
  GetPage(name:AppRoutes.create,page:()=>const CreateView(),binding:CreateBinding()),
  GetPage(name:AppRoutes.history,page:()=>const HistoryView()),
 ];
}
