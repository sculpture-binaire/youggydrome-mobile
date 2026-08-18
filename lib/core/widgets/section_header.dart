import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Titre de section avec lien « Tout voir » facultatif (accueil, bibliothèque).
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.onSeeAll,
    this.seeAllLabel = 'Tout voir',
    this.leadingIcon,
    this.padding = const EdgeInsets.fromLTRB(20, 26, 20, 12),
  });

  final String title;
  final VoidCallback? onSeeAll;
  final String seeAllLabel;
  final IconData? leadingIcon;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: <Widget>[
          if (leadingIcon != null) ...<Widget>[
            Icon(leadingIcon, size: 20, color: AppColors.primaryOf(context)),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryOf(context),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                children: <Widget>[
                  Text(seeAllLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Titre d'écran en deux tons, à l'image des maquettes (« Biblio**thèque** »).
class TwoToneTitle extends StatelessWidget {
  const TwoToneTitle({super.key, required this.first, required this.second});

  final String first;
  final String second;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.1),
        children: <InlineSpan>[
          TextSpan(text: first),
          TextSpan(text: second, style: TextStyle(color: AppColors.primaryOf(context))),
        ],
      ),
    );
  }
}
