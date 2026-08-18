import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/accent_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../shared/api/api_client.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

/// Réglages : profil, entretien du cache, à propos, déconnexion.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
          child: TwoToneTitle(first: 'Ré', second: 'glages'),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            'Personnalisez votre expérience YouggyDrome.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ),
        const _ProfileCard(),
        const SectionHeader(title: 'Apparence'),
        const _AppearanceCard(),
        const SectionHeader(title: 'Serveur'),
        const _ServerCard(),
        const SectionHeader(title: 'Entretien'),
        const _MaintenanceCard(),
        const SectionHeader(title: 'Autres'),
        const _AboutCard(),
        const SizedBox(height: 22),
        const _LogoutTile(),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) {
    final String username = context.select<AuthBloc, String>(
      (AuthBloc bloc) => bloc.state.username ?? '',
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primaryOf(context).withValues(alpha: 0.28)),
        gradient: LinearGradient(
          colors: <Color>[
            AppColors.primaryOf(context).withValues(alpha: 0.26),
            AppColors.secondary.withValues(alpha: 0.18),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.brandGradientOf(context),
            ),
            child: Center(
              child: Text(
                username.isEmpty ? '?' : username.substring(0, 1).toUpperCase(),
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  username,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Compte Navidrome',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServerCard extends StatelessWidget {
  const _ServerCard();

  @override
  Widget build(BuildContext context) {
    return _SettingsGroup(
      children: <Widget>[
        _SettingsRow(
          icon: Icons.dns_rounded,
          title: 'Serveur',
          subtitle: 'Adresse du BFF YouggyDrome',
          trailing: Flexible(
            child: Text(
              Uri.parse(sl<ApiClient>().baseUrl).host,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.primaryOf(context), fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }
}

class _MaintenanceCard extends StatefulWidget {
  const _MaintenanceCard();

  @override
  State<_MaintenanceCard> createState() => _MaintenanceCardState();
}

class _MaintenanceCardState extends State<_MaintenanceCard> {
  bool _clearing = false;

  Future<void> _clearCache() async {
    setState(() => _clearing = true);
    await DefaultCacheManager().emptyCache();
    imageCache.clear();
    if (!mounted) return;
    setState(() => _clearing = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Cache des pochettes vidé.')));
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsGroup(
      children: <Widget>[
        _SettingsRow(
          icon: Icons.cleaning_services_rounded,
          title: 'Vider le cache des pochettes',
          subtitle: 'Libère de l’espace et force le rechargement',
          onTap: _clearing ? null : _clearCache,
          trailing: _clearing
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryOf(context)),
                )
              : const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
        ),
      ],
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (BuildContext context, AsyncSnapshot<PackageInfo> snapshot) {
        final String version = snapshot.hasData
            ? '${snapshot.data!.version} (${snapshot.data!.buildNumber})'
            : '—';
        return _SettingsGroup(
          children: <Widget>[
            _SettingsRow(
              icon: Icons.info_outline_rounded,
              title: 'À propos',
              subtitle: 'YouggyDrome Mobile',
              trailing: Text(
                version,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LogoutTile extends StatelessWidget {
  const _LogoutTile();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _confirm(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: AppColors.danger.withValues(alpha: 0.16),
                  ),
                  child: const Icon(Icons.logout_rounded, color: AppColors.danger, size: 20),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Déconnexion',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      Text('Se déconnecter de votre compte',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirm(BuildContext context) async {
    final AuthBloc bloc = context.read<AuthBloc>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('La lecture en cours sera arrêtée.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) bloc.add(const AuthLogoutRequested());
  }
}

/// Sélecteur de couleur d'accent : palette prédéfinie, application immédiate,
/// persistance locale + par compte (via l'`AccentController`).
class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context) {
    final AccentController accent = sl<AccentController>();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text("Couleur d'accent",
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 2),
          const Text(
            'Personnalise la couleur des boutons, sélections et barres de lecture.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          ValueListenableBuilder<Color>(
            valueListenable: accent,
            builder: (BuildContext context, Color current, Widget? _) {
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: kAccentPalette.map((AccentOption option) {
                  final bool selected = option.color.toARGB32() == current.toARGB32();
                  return _Swatch(
                    option: option,
                    selected: selected,
                    onTap: () => accent.choose(option.color),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.option, required this.selected, required this.onTap});

  final AccentOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Accent ${option.name}',
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: option.color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? Colors.white : Colors.white24,
              width: selected ? 3 : 1,
            ),
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: option.color.withValues(alpha: 0.5),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: selected
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 22)
              : null,
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                color: AppColors.primaryOf(context).withValues(alpha: 0.16),
              ),
              child: Icon(icon, color: AppColors.primaryOf(context), size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
