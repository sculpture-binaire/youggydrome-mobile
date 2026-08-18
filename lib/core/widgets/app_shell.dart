import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/player/presentation/widgets/mini_player.dart';
import '../theme/app_colors.dart';

/// Coquille des cinq onglets : contenu, mini-lecteur et barre de navigation.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const List<_Tab> _tabs = <_Tab>[
    _Tab(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Accueil'),
    _Tab(icon: Icons.search_rounded, activeIcon: Icons.search_rounded, label: 'Recherche'),
    _Tab(
      icon: Icons.library_music_outlined,
      activeIcon: Icons.library_music_rounded,
      label: 'Bibliothèque',
    ),
    _Tab(icon: Icons.graphic_eq_rounded, activeIcon: Icons.graphic_eq_rounded, label: 'En cours'),
    _Tab(
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
      label: 'Réglages',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(bottom: false, child: navigationShell),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Le mini-lecteur n'apparaît pas dans l'onglet « En cours » : il y ferait doublon.
          if (navigationShell.currentIndex != 3) const MiniPlayer(),
          _BottomBar(navigationShell: navigationShell),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.86),
            border: const Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: List<Widget>.generate(AppShell._tabs.length, (int index) {
                  return Expanded(
                    child: _TabButton(
                      tab: AppShell._tabs[index],
                      active: navigationShell.currentIndex == index,
                      onTap: () => navigationShell.goBranch(
                        index,
                        initialLocation: index == navigationShell.currentIndex,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.active, required this.onTap});

  final _Tab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: active ? AppColors.primaryOf(context).withValues(alpha: 0.20) : Colors.transparent,
              ),
              child: Icon(
                active ? tab.activeIcon : tab.icon,
                size: 23,
                color: active ? AppColors.primaryOf(context) : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              tab.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? AppColors.primaryOf(context) : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab {
  const _Tab({required this.icon, required this.activeIcon, required this.label});

  final IconData icon;
  final IconData activeIcon;
  final String label;
}
