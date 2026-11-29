
import 'package:flutter/material.dart';

class RatingStars extends StatelessWidget {
  final int rating;
  final int maxRating;
  final double size;
  final bool interactive;
  final ValueChanged<int>? onRatingChanged;
  final Color activeColor;
  final Color inactiveColor;

  const RatingStars({
    super.key,
    required this.rating,
    this.maxRating = 5,
    this.size = 30,
    this.interactive = false,
    this.onRatingChanged,
    this.activeColor = const Color(0xFFFFB800),
    this.inactiveColor = const Color(0xFFD1D5DB),
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(maxRating, (index) {
        final starNumber = index + 1;

        return GestureDetector(
          onTap: interactive
              ? () => onRatingChanged?.call(starNumber)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(
              starNumber <= rating
                  ? Icons.star_rounded
                  : Icons.star_outline_rounded,
              size: size,
              color: starNumber <= rating
                  ? activeColor
                  : inactiveColor,
            ),
          ),
        );
      }),
    );
  }
}
