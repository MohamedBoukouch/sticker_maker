import 'package:flutter/material.dart';

class CreateBanner extends StatelessWidget {
  const CreateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 154,
      margin: const EdgeInsets.only(bottom: 22),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(colors: [Color(0xFF7154F4), Color(0xFF8D65FF)]),
      ),
      child: Stack(children: [
        Positioned(right: -10, top: -8, bottom: -8, width: 215, child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.network('https://media1.tenor.com/m/WxbALsyxywcAAAAd/cyber-monday.gif', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        )),
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          colors: [const Color(0xFF7656F5), const Color(0xFF7656F5).withOpacity(0)],
          stops: const [0.0, 0.8],
        )))),
        const Positioned(left: 18, top: 19, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Free trial', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF7255F5), backgroundColor: Colors.white, fontSize: 12)),
          SizedBox(height: 9),
          SizedBox(width: 210, child: Text('Make a meme sticker\nwith your face', style: TextStyle(fontSize: 21, height: 1.12, fontWeight: FontWeight.w800, color: Colors.white))),
        ])),
      ]),
    );
  }
}
