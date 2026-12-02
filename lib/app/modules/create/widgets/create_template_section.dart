import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/create_controller.dart';


class CreateTemplateSection extends StatelessWidget {
  const CreateTemplateSection({super.key, required this.title, required this.items});
  final String title;
  final List<({String label, String image, String prompt})> items;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CreateController>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 12), child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800))),
      SizedBox(height: 164, child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final item = items[i];
          return InkWell(
            onTap: () => controller.useTemplate(item.prompt),
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(width: 150, child: Stack(fit: StackFit.expand, children: [
              ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(item.image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xFF34343A), child: const Icon(Icons.image_outlined, color: Colors.white54, size: 40)))),
              DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xCC000000)], stops: [0.45, 1]))),
              Positioned(left: 12, right: 12, bottom: 12, child: Text(item.label, maxLines: 2, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
            ])),
          );
        },
      )),
      const SizedBox(height: 22),
    ]);
  }
}
