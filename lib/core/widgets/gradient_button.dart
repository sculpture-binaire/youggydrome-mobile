import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Bouton principal au dégradé signature (connexion, « Écouter »).
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.busy = false,
    this.height = 54,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !busy;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.brandGradientHOf(context),
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: enabled ? AppColors.glowOf(context, blur: 18) : null,
        ),
        child: SizedBox(
          height: height,
          width: expand ? double.infinity : null,
          child: TextButton(
            onPressed: enabled ? onPressed : null,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: expand ? 20 : 26),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(height / 2)),
            ),
            child: busy ? _spinner() : _content(),
          ),
        ),
      ),
    );
  }

  Widget _spinner() {
    return const SizedBox(
      width: 22,
      height: 22,
      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
    );
  }

  Widget _content() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (icon != null) ...<Widget>[Icon(icon, size: 22), const SizedBox(width: 10)],
        Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
      ],
    );
  }
}

/// Bouton secondaire : fond translucide, bordure discrète (♥, partage, radio).
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.child,
    this.onPressed,
    this.height = 54,
    this.width,
    this.active = false,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final double height;
  final double? width;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: width,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: active ? AppColors.primaryOf(context).withValues(alpha: 0.18) : AppColors.surface,
          foregroundColor: active ? AppColors.primaryOf(context) : AppColors.text,
          side: BorderSide(color: active ? AppColors.primaryOf(context) : AppColors.border),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(height / 3.2)),
        ),
        child: child,
      ),
    );
  }
}
