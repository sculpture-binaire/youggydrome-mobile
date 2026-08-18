import 'package:flutter/material.dart';

/// Rangée défilante des carrousels d'accueil et de bibliothèque.
class HorizontalCarousel extends StatelessWidget {
  const HorizontalCarousel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    this.spacing = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double height;
  final double spacing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: itemCount,
        clipBehavior: Clip.none,
        separatorBuilder: (BuildContext context, int index) => SizedBox(width: spacing),
        itemBuilder: itemBuilder,
      ),
    );
  }
}
