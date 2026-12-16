import 'package:flutter/material.dart';

import '../constants.dart';

class SoqakLogo extends StatelessWidget {
  const SoqakLogo({
    super.key,
    this.iconSize = 42,
    this.textSize = 22,
    this.light = false,
  });

  final double iconSize;
  final double textSize;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final foreground = light ? Colors.white : primaryColor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: iconSize,
          height: iconSize,
          decoration: BoxDecoration(
            color: light ? Colors.white.withValues(alpha: 0.12) : primaryColor,
            borderRadius: BorderRadius.circular(iconSize * 0.3),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.shopping_bag_rounded,
                size: iconSize * 0.62,
                color: Colors.white,
              ),
              Positioned(
                top: iconSize * 0.16,
                right: iconSize * 0.13,
                child: Container(
                  width: iconSize * 0.2,
                  height: iconSize * 0.2,
                  decoration: const BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 9),
        Text(
          'سوقك',
          style: TextStyle(
            color: foreground,
            fontSize: textSize,
            fontWeight: FontWeight.w900,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
