import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/create_controller.dart';

class CreatePromptBox extends StatelessWidget {
  const CreatePromptBox({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<CreateController>();
    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF303036),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF8064F8), width: 1.4),
      ),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Obx(() => Container(
            width: 82,
            height: 88,
            decoration: BoxDecoration(
              color: const Color(0xFF202024),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFF777781)),
            ),
            child: Icon(c.selectedMediaPath.value.isEmpty
                ? Icons.add_photo_alternate_outlined
                : Icons.check_circle, size: 32, color: const Color(0xFF8B8B94)),
          )),
          const SizedBox(width: 12),
          Expanded(child: TextField(
            controller: c.promptController,
            onChanged: c.setPrompt,
            maxLines: 3,
            minLines: 2,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'What would you like to create?',
              hintStyle: TextStyle(color: Color(0xFF9A9AA3), fontWeight: FontWeight.w600),
              contentPadding: EdgeInsets.zero,
            ),
          )),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          _mediaButton(c, 'image', Icons.image_outlined, 'Photo'),
          const SizedBox(width: 6),
          _mediaButton(c, 'gif', Icons.gif_box_outlined, 'GIF'),
          const SizedBox(width: 6),
          _mediaButton(c, 'video', Icons.video_library_outlined, 'Video'),
          const Spacer(),
          SizedBox(width: 54, height: 44, child: FilledButton(
            onPressed: c.createSticker,
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7357F5), padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
            child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 25),
          )),
        ]),
      ]),
    );
  }


  Widget _mediaButton(CreateController c, String type, IconData icon, String label) {
    return Expanded(child: Obx(() {
      final selected = c.selectedMediaType.value == type;
      return InkWell(
        onTap: () => c.pickMedia(type),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 34,
          decoration: BoxDecoration(color: selected ? const Color(0xFF49424F) : const Color(0xFF26262C), borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: selected ? const Color(0xFFB9A8FF) : const Color(0xFF8D8D96)),
            const SizedBox(width: 3),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: selected ? const Color(0xFFB9A8FF) : const Color(0xFFAAAAAF))),
          ]),
        ),
      );
    }));
  }
}
