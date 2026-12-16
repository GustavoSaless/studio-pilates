import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Marca do estúdio: figura em equilíbrio sobre fundo sálvia, com ponto dourado.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 42});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(size * .28)),
      child: Stack(children: [
        Center(child: Icon(Icons.self_improvement_rounded, color: Colors.white, size: size * .62)),
        Positioned(
          right: size * .14,
          top: size * .14,
          child: Container(
            width: size * .14,
            height: size * .14,
            decoration: const BoxDecoration(color: Color(0xFFD9B979), shape: BoxShape.circle),
          ),
        ),
      ]),
    );
  }
}
