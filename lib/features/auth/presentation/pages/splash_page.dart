import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/brand_logo.dart';

/// Écran de démarrage : logo, tagline et trois points d'attente animés.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: <Color>[Color(0xFF181233), AppColors.background],
            radius: 0.9,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Spacer(),
              _Logo(),
              SizedBox(height: 26),
              _Wordmark(),
              SizedBox(height: 10),
              Text(
                'Votre musique, partout',
                style: TextStyle(color: AppColors.textMuted, fontSize: 16),
              ),
              Spacer(),
              _LoadingDots(),
              SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return const BrandLogo(size: 168);
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800),
        children: <InlineSpan>[
          TextSpan(text: 'Youggy', style: TextStyle(color: AppColors.primaryOf(context))),
          const TextSpan(text: 'Drome'),
        ],
      ),
    );
  }
}

/// Trois points qui pulsent en violet, rose puis bleu, comme dans la maquette.
class _LoadingDots extends StatefulWidget {
  const _LoadingDots();

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  // Non statique et paramétré par le contexte : l'accent est lu sur le thème
  // reconstruit, donc les points suivent immédiatement la couleur choisie.
  List<Color> _colorsOf(BuildContext context) => <Color>[
        AppColors.primaryOf(context),
        AppColors.accent,
        AppColors.secondary,
      ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final List<Color> colors = _colorsOf(context);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(colors.length, (int index) {
            final double phase = (_controller.value - index * 0.18) % 1.0;
            final double opacity = 0.35 + 0.65 * (1 - (phase * 2 - 1).abs()).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors[index].withValues(alpha: opacity),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
